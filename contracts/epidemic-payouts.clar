;; Epidemic Payouts
;; Pays when risk index exceeds alert thresholds for N weeks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-invalid-data (err u301))
(define-constant err-policy-not-found (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-insufficient-funds (err u304))
(define-constant err-already-paid (err u305))
(define-constant err-threshold-not-met (err u306))
(define-constant err-policy-expired (err u307))
(define-constant err-policy-inactive (err u308))

;; Policy thresholds
(define-constant min-consecutive-weeks u3)
(define-constant max-consecutive-weeks u12)
(define-constant min-premium u100000)  ;; 0.1 STX in microSTX
(define-constant max-payout-multiplier u10)

;; Data Variables
(define-data-var total-policies uint u0)
(define-data-var total-payouts uint u0)
(define-data-var pool-balance uint u0)
(define-data-var authorized-processors (list 10 principal) (list))

;; Data Maps
(define-map policy-registry
  { policy-id: uint }
  {
    policyholder: principal,
    district-id: (string-ascii 50),
    premium-paid: uint,
    coverage-amount: uint,
    risk-threshold: uint,  ;; Minimum risk score to trigger
    consecutive-weeks-required: uint,
    start-week: uint,
    end-week: uint,
    active: bool,
    payout-triggered: bool
  }
)

(define-map policyholder-policies
  { holder: principal }
  { policy-ids: (list 20 uint) }
)

(define-map weekly-trigger-tracking
  { policy-id: uint, week: uint }
  {
    risk-score: uint,
    threshold-met: bool,
    consecutive-count: uint
  }
)

(define-map payout-claims
  { policy-id: uint }
  {
    claim-week: uint,
    risk-score: uint,
    consecutive-weeks: uint,
    payout-amount: uint,
    paid: bool,
    payment-timestamp: uint
  }
)

(define-map district-pool-allocation
  { district-id: (string-ascii 50) }
  {
    total-allocated: uint,
    total-paid: uint,
    active-policies: uint
  }
)

;; Authorization Functions
(define-public (add-payout-processor (processor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-processors 
      (unwrap! (as-max-len? (append (var-get authorized-processors) processor) u10) err-invalid-data)))
  )
)

(define-private (is-authorized)
  (or 
    (is-eq tx-sender contract-owner)
    (is-some (index-of (var-get authorized-processors) tx-sender))
  )
)

;; Policy Management Functions
(define-public (create-policy
  (district-id (string-ascii 50))
  (premium uint)
  (coverage-amount uint)
  (risk-threshold uint)
  (consecutive-weeks uint)
  (start-week uint)
  (duration-weeks uint))
  (let
    (
      (policy-id (+ (var-get total-policies) u1))
      (end-week (+ start-week duration-weeks))
    )
    (asserts! (>= premium min-premium) err-invalid-data)
    (asserts! (and (>= consecutive-weeks min-consecutive-weeks) 
                   (<= consecutive-weeks max-consecutive-weeks)) err-invalid-data)
    (asserts! (<= risk-threshold u100) err-invalid-data)
    (asserts! (<= coverage-amount (* premium max-payout-multiplier)) err-invalid-data)
    
    ;; Transfer premium to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Create policy
    (map-set policy-registry
      { policy-id: policy-id }
      {
        policyholder: tx-sender,
        district-id: district-id,
        premium-paid: premium,
        coverage-amount: coverage-amount,
        risk-threshold: risk-threshold,
        consecutive-weeks-required: consecutive-weeks,
        start-week: start-week,
        end-week: end-week,
        active: true,
        payout-triggered: false
      }
    )
    
    ;; Add to policyholder's list
    (update-policyholder-list tx-sender policy-id)
    
    ;; Update pool and allocation
    (var-set pool-balance (+ (var-get pool-balance) premium))
    (var-set total-policies policy-id)
    (update-district-allocation district-id coverage-amount)
    
    (ok policy-id)
  )
)

(define-private (update-policyholder-list (holder principal) (policy-id uint))
  (let
    (
      (current-list (default-to { policy-ids: (list) } 
        (map-get? policyholder-policies { holder: holder })))
      (new-list (unwrap-panic (as-max-len? 
        (append (get policy-ids current-list) policy-id) u20)))
    )
    (map-set policyholder-policies
      { holder: holder }
      { policy-ids: new-list }
    )
    true
  )
)

(define-private (update-district-allocation (district-id (string-ascii 50)) (amount uint))
  (let
    (
      (current (default-to 
        { total-allocated: u0, total-paid: u0, active-policies: u0 }
        (map-get? district-pool-allocation { district-id: district-id })))
    )
    (map-set district-pool-allocation
      { district-id: district-id }
      {
        total-allocated: (+ (get total-allocated current) amount),
        total-paid: (get total-paid current),
        active-policies: (+ (get active-policies current) u1)
      }
    )
    true
  )
)

;; Monitoring and Trigger Functions
(define-public (update-weekly-status
  (policy-id uint)
  (week uint)
  (risk-score uint))
  (let
    (
      (policy (unwrap! (map-get? policy-registry { policy-id: policy-id }) err-policy-not-found))
      (threshold-met (>= risk-score (get risk-threshold policy)))
      (prev-week-data (map-get? weekly-trigger-tracking { policy-id: policy-id, week: (- week u1) }))
      (consecutive-count (if threshold-met
        (match prev-week-data
          prev-data (if (get threshold-met prev-data)
            (+ (get consecutive-count prev-data) u1)
            u1
          )
          u1
        )
        u0
      ))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (get active policy) err-policy-inactive)
    (asserts! (and (>= week (get start-week policy)) (<= week (get end-week policy))) err-policy-expired)
    
    (map-set weekly-trigger-tracking
      { policy-id: policy-id, week: week }
      {
        risk-score: risk-score,
        threshold-met: threshold-met,
        consecutive-count: consecutive-count
      }
    )
    
    ;; Check if payout should be triggered
    (if (and threshold-met 
             (>= consecutive-count (get consecutive-weeks-required policy))
             (not (get payout-triggered policy)))
      (trigger-payout policy-id week risk-score consecutive-count)
      (ok false)
    )
  )
)

(define-private (trigger-payout (policy-id uint) (week uint) (risk-score uint) (consecutive-weeks uint))
  (let
    (
      (policy (unwrap! (map-get? policy-registry { policy-id: policy-id }) err-policy-not-found))
      (payout-amount (get coverage-amount policy))
    )
    ;; Mark policy as triggered
    (map-set policy-registry
      { policy-id: policy-id }
      (merge policy { payout-triggered: true, active: false })
    )
    
    ;; Record claim
    (map-set payout-claims
      { policy-id: policy-id }
      {
        claim-week: week,
        risk-score: risk-score,
        consecutive-weeks: consecutive-weeks,
        payout-amount: payout-amount,
        paid: false,
        payment-timestamp: u0
      }
    )
    
    (ok true)
  )
)

;; Payout Execution
(define-public (execute-payout (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policy-registry { policy-id: policy-id }) err-policy-not-found))
      (claim (unwrap! (map-get? payout-claims { policy-id: policy-id }) err-threshold-not-met))
      (payout-amount (get payout-amount claim))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (get payout-triggered policy) err-threshold-not-met)
    (asserts! (not (get paid claim)) err-already-paid)
    (asserts! (>= (var-get pool-balance) payout-amount) err-insufficient-funds)
    
    ;; Execute transfer
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get policyholder policy))))
    
    ;; Update claim status
    (map-set payout-claims
      { policy-id: policy-id }
      (merge claim { paid: true, payment-timestamp: stacks-block-height })
    )
    
    ;; Update balances
    (var-set pool-balance (- (var-get pool-balance) payout-amount))
    (var-set total-payouts (+ (var-get total-payouts) payout-amount))
    
    ;; Update district allocation
    (update-district-payout (get district-id policy) payout-amount)
    
    (ok payout-amount)
  )
)

(define-private (update-district-payout (district-id (string-ascii 50)) (amount uint))
  (let
    (
      (current (unwrap-panic (map-get? district-pool-allocation { district-id: district-id })))
    )
    (begin
      (map-set district-pool-allocation
        { district-id: district-id }
        (merge current { total-paid: (+ (get total-paid current) amount) })
      )
      true
    )
  )
)

;; Read-only Functions
(define-read-only (get-policy (policy-id uint))
  (map-get? policy-registry { policy-id: policy-id })
)

(define-read-only (get-policyholder-policies (holder principal))
  (map-get? policyholder-policies { holder: holder })
)

(define-read-only (get-weekly-status (policy-id uint) (week uint))
  (map-get? weekly-trigger-tracking { policy-id: policy-id, week: week })
)

(define-read-only (get-claim (policy-id uint))
  (map-get? payout-claims { policy-id: policy-id })
)

(define-read-only (get-district-allocation (district-id (string-ascii 50)))
  (map-get? district-pool-allocation { district-id: district-id })
)

(define-read-only (get-pool-balance)
  (var-get pool-balance)
)

(define-read-only (get-total-policies)
  (var-get total-policies)
)

(define-read-only (get-total-payouts)
  (var-get total-payouts)
)

(define-read-only (is-policy-triggered (policy-id uint))
  (match (map-get? policy-registry { policy-id: policy-id })
    policy (get payout-triggered policy)
    false
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

