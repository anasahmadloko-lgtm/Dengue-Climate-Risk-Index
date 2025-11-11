;; Outbreak Proxy Model
;; Maps suitability anomalies to incidence risk per district

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-data (err u201))
(define-constant err-district-not-found (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-insufficient-data (err u204))

;; Risk level thresholds
(define-constant risk-low u25)
(define-constant risk-moderate u50)
(define-constant risk-high u75)
(define-constant risk-critical u90)

;; Anomaly thresholds (percentage deviation from baseline)
(define-constant anomaly-threshold-low u10)
(define-constant anomaly-threshold-moderate u25)
(define-constant anomaly-threshold-high u40)

;; Data Variables
(define-data-var authorized-analyzers (list 10 principal) (list))
(define-data-var risk-multiplier uint u100)  ;; Base multiplier (100 = 1.0x)

;; Data Maps
(define-map district-risk-profiles
  { district-id: (string-ascii 50) }
  {
    population-density: uint,  ;; People per sq km
    vulnerability-index: uint, ;; 0-100 score
    healthcare-capacity: uint, ;; Beds per 10000 people
    historical-cases: uint     ;; Average annual cases
  }
)

(define-map weekly-risk-assessments
  { district-id: (string-ascii 50), week: uint }
  {
    suitability-score: uint,
    baseline-score: uint,
    anomaly-percentage: uint,
    risk-score: uint,
    risk-level: (string-ascii 20),
    timestamp: uint
  }
)

(define-map district-alert-status
  { district-id: (string-ascii 50) }
  {
    current-risk-level: (string-ascii 20),
    consecutive-high-weeks: uint,
    last-alert-week: uint,
    total-alerts: uint
  }
)

(define-map incidence-projections
  { district-id: (string-ascii 50), week: uint }
  {
    projected-cases: uint,
    confidence-level: uint,  ;; 0-100
    risk-score: uint
  }
)

;; Authorization Functions
(define-public (add-analyzer (analyzer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-analyzers 
      (unwrap! (as-max-len? (append (var-get authorized-analyzers) analyzer) u10) err-invalid-data)))
  )
)

(define-private (is-authorized)
  (or 
    (is-eq tx-sender contract-owner)
    (is-some (index-of (var-get authorized-analyzers) tx-sender))
  )
)

;; Risk Calculation Functions
(define-private (calculate-anomaly-percentage (current uint) (baseline uint))
  (if (is-eq baseline u0)
    u0
    (if (> current baseline)
      (/ (* (- current baseline) u100) baseline)
      u0
    )
  )
)

(define-private (calculate-base-risk-score (anomaly uint) (suitability uint))
  (let
    (
      (anomaly-factor (if (>= anomaly anomaly-threshold-high)
        u150
        (if (>= anomaly anomaly-threshold-moderate)
          u125
          (if (>= anomaly anomaly-threshold-low)
            u110
            u100
          )
        )
      ))
    )
    ;; Apply anomaly factor to suitability score
    (/ (* suitability anomaly-factor) u100)
  )
)

(define-private (determine-risk-level (risk-score uint))
  (if (>= risk-score risk-critical)
    "critical"
    (if (>= risk-score risk-high)
      "high"
      (if (>= risk-score risk-moderate)
        "moderate"
        "low"
      )
    )
  )
)

(define-private (calculate-adjusted-risk 
  (base-risk uint)
  (pop-density uint)
  (vulnerability uint)
  (healthcare uint))
  (let
    (
      ;; Normalize inputs
      (density-factor (if (> pop-density u1000) u120 (if (> pop-density u500) u110 u100)))
      (vuln-factor (+ u100 (/ vulnerability u5)))  ;; Max 20% increase
      (health-factor (if (< healthcare u10) u120 (if (< healthcare u20) u110 u100)))
    )
    ;; Apply all factors
    (/ (* (* (* base-risk density-factor) vuln-factor) health-factor) u1000000)
  )
)

;; Public Functions
(define-public (set-district-profile
  (district-id (string-ascii 50))
  (pop-density uint)
  (vulnerability uint)
  (healthcare uint)
  (historical-cases uint))
  (begin
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (<= vulnerability u100) err-invalid-data)
    
    (map-set district-risk-profiles
      { district-id: district-id }
      {
        population-density: pop-density,
        vulnerability-index: vulnerability,
        healthcare-capacity: healthcare,
        historical-cases: historical-cases
      }
    )
    (ok true)
  )
)

(define-public (assess-weekly-risk
  (district-id (string-ascii 50))
  (week uint)
  (suitability-score uint)
  (baseline-score uint))
  (let
    (
      (anomaly (calculate-anomaly-percentage suitability-score baseline-score))
      (base-risk (calculate-base-risk-score anomaly suitability-score))
      (profile (unwrap! (map-get? district-risk-profiles { district-id: district-id }) err-district-not-found))
      (adjusted-risk (calculate-adjusted-risk 
        base-risk
        (get population-density profile)
        (get vulnerability-index profile)
        (get healthcare-capacity profile)
      ))
      (final-risk (if (> adjusted-risk u100) u100 adjusted-risk))
      (risk-level (determine-risk-level final-risk))
    )
    (asserts! (is-authorized) err-unauthorized)
    
    ;; Store risk assessment
    (map-set weekly-risk-assessments
      { district-id: district-id, week: week }
      {
        suitability-score: suitability-score,
        baseline-score: baseline-score,
        anomaly-percentage: anomaly,
        risk-score: final-risk,
        risk-level: risk-level,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update alert status
    (update-alert-status district-id week risk-level)
    
    (ok final-risk)
  )
)

(define-private (update-alert-status 
  (district-id (string-ascii 50))
  (week uint)
  (risk-level (string-ascii 20)))
  (let
    (
      (current-status (default-to 
        { current-risk-level: "low", consecutive-high-weeks: u0, last-alert-week: u0, total-alerts: u0 }
        (map-get? district-alert-status { district-id: district-id })
      ))
      (is-high-risk (or (is-eq risk-level "high") (is-eq risk-level "critical")))
      (new-consecutive (if is-high-risk 
        (+ (get consecutive-high-weeks current-status) u1)
        u0
      ))
      (new-total (if (and is-high-risk (is-eq (get consecutive-high-weeks current-status) u0))
        (+ (get total-alerts current-status) u1)
        (get total-alerts current-status)
      ))
    )
    (map-set district-alert-status
      { district-id: district-id }
      {
        current-risk-level: risk-level,
        consecutive-high-weeks: new-consecutive,
        last-alert-week: (if is-high-risk week (get last-alert-week current-status)),
        total-alerts: new-total
      }
    )
    true
  )
)

(define-public (project-incidence
  (district-id (string-ascii 50))
  (week uint)
  (risk-score uint))
  (let
    (
      (profile (unwrap! (map-get? district-risk-profiles { district-id: district-id }) err-district-not-found))
      (historical (get historical-cases profile))
      ;; Project cases based on risk score relative to baseline
      (projection (/ (* historical (+ u100 risk-score)) u100))
      (confidence (if (>= risk-score risk-high) u85 (if (>= risk-score risk-moderate) u70 u50)))
    )
    (asserts! (is-authorized) err-unauthorized)
    
    (map-set incidence-projections
      { district-id: district-id, week: week }
      {
        projected-cases: projection,
        confidence-level: confidence,
        risk-score: risk-score
      }
    )
    (ok projection)
  )
)

;; Read-only Functions
(define-read-only (get-district-profile (district-id (string-ascii 50)))
  (map-get? district-risk-profiles { district-id: district-id })
)

(define-read-only (get-weekly-assessment (district-id (string-ascii 50)) (week uint))
  (map-get? weekly-risk-assessments { district-id: district-id, week: week })
)

(define-read-only (get-alert-status (district-id (string-ascii 50)))
  (map-get? district-alert-status { district-id: district-id })
)

(define-read-only (get-incidence-projection (district-id (string-ascii 50)) (week uint))
  (map-get? incidence-projections { district-id: district-id, week: week })
)

(define-read-only (get-risk-score (district-id (string-ascii 50)) (week uint))
  (match (map-get? weekly-risk-assessments { district-id: district-id, week: week })
    assessment (some (get risk-score assessment))
    none
  )
)

(define-read-only (is-high-risk-district (district-id (string-ascii 50)))
  (match (map-get? district-alert-status { district-id: district-id })
    status (let
      (
        (level (get current-risk-level status))
      )
      (or (is-eq level "high") (is-eq level "critical"))
    )
    false
  )
)

(define-read-only (get-consecutive-high-weeks (district-id (string-ascii 50)))
  (match (map-get? district-alert-status { district-id: district-id })
    status (some (get consecutive-high-weeks status))
    none
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; title: outbreak-proxy-model
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

