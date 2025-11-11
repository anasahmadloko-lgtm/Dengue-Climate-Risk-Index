;; Vector Suitability Oracle
;; Combines temperature, RH, and precipitation for Aedes index

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-data (err u101))
(define-constant err-district-not-found (err u102))
(define-constant err-unauthorized (err u103))

;; Temperature thresholds for Aedes aegypti (Celsius * 10 for precision)
(define-constant temp-min u150)  ;; 15.0C
(define-constant temp-optimal-low u250)  ;; 25.0C
(define-constant temp-optimal-high u300)  ;; 30.0C
(define-constant temp-max u350)  ;; 35.0C

;; Humidity thresholds (percentage)
(define-constant humidity-min u60)
(define-constant humidity-optimal u80)

;; Precipitation thresholds (mm per week)
(define-constant precip-min u5)
(define-constant precip-optimal u50)

;; Data Variables
(define-data-var authorized-providers (list 10 principal) (list))

;; Data Maps
(define-map climate-data
  { district-id: (string-ascii 50), week: uint }
  {
    temperature: uint,  ;; Temperature * 10 (e.g., 285 = 28.5C)
    humidity: uint,     ;; Relative humidity percentage
    precipitation: uint, ;; Rainfall in mm
    suitability-score: uint,  ;; Calculated score 0-100
    timestamp: uint
  }
)

(define-map district-baselines
  { district-id: (string-ascii 50) }
  {
    avg-temperature: uint,
    avg-humidity: uint,
    avg-precipitation: uint,
    baseline-suitability: uint
  }
)

(define-map district-weekly-history
  { district-id: (string-ascii 50), week: uint }
  { suitability-score: uint }
)

;; Authorization Functions
(define-public (add-data-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-providers 
      (unwrap! (as-max-len? (append (var-get authorized-providers) provider) u10) err-invalid-data)))
  )
)

(define-public (remove-data-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-providers 
      (filter is-not-provider (var-get authorized-providers))))
  )
)

(define-private (is-not-provider (p principal))
  (not (is-eq p tx-sender))
)

(define-private (is-authorized-provider)
  (or 
    (is-eq tx-sender contract-owner)
    (is-some (index-of (var-get authorized-providers) tx-sender))
  )
)

;; Suitability Calculation Functions
(define-private (calculate-temperature-score (temp uint))
  (if (or (< temp temp-min) (> temp temp-max))
    u0
    (if (and (>= temp temp-optimal-low) (<= temp temp-optimal-high))
      u100
      (if (< temp temp-optimal-low)
        ;; Below optimal: scale from temp-min to temp-optimal-low
        (/ (* (- temp temp-min) u100) (- temp-optimal-low temp-min))
        ;; Above optimal: scale from temp-optimal-high to temp-max
        (/ (* (- temp-max temp) u100) (- temp-max temp-optimal-high))
      )
    )
  )
)

(define-private (calculate-humidity-score (humidity uint))
  (if (< humidity humidity-min)
    u0
    (if (>= humidity humidity-optimal)
      u100
      ;; Scale from humidity-min to humidity-optimal
      (/ (* (- humidity humidity-min) u100) (- humidity-optimal humidity-min))
    )
  )
)

(define-private (calculate-precipitation-score (precip uint))
  (if (< precip precip-min)
    u0
    (if (>= precip precip-optimal)
      u100
      ;; Scale from precip-min to precip-optimal
      (/ (* (- precip precip-min) u100) (- precip-optimal precip-min))
    )
  )
)

(define-private (calculate-suitability (temp uint) (humidity uint) (precip uint))
  (let
    (
      (temp-score (calculate-temperature-score temp))
      (humidity-score (calculate-humidity-score humidity))
      (precip-score (calculate-precipitation-score precip))
    )
    ;; Weighted average: 40% temp, 35% humidity, 25% precip
    (/ (+ (* temp-score u40) (* humidity-score u35) (* precip-score u25)) u100)
  )
)

;; Public Functions
(define-public (submit-climate-data 
  (district-id (string-ascii 50))
  (week uint)
  (temperature uint)
  (humidity uint)
  (precipitation uint))
  (let
    (
      (suitability (calculate-suitability temperature humidity precipitation))
    )
    (asserts! (is-authorized-provider) err-unauthorized)
    (asserts! (and (> temperature u0) (<= temperature u500)) err-invalid-data)
    (asserts! (<= humidity u100) err-invalid-data)
    (asserts! (<= precipitation u500) err-invalid-data)
    
    (map-set climate-data
      { district-id: district-id, week: week }
      {
        temperature: temperature,
        humidity: humidity,
        precipitation: precipitation,
        suitability-score: suitability,
        timestamp: stacks-block-height
      }
    )
    
    (map-set district-weekly-history
      { district-id: district-id, week: week }
      { suitability-score: suitability }
    )
    
    (ok suitability)
  )
)

(define-public (set-district-baseline
  (district-id (string-ascii 50))
  (avg-temp uint)
  (avg-humidity uint)
  (avg-precip uint))
  (begin
    (asserts! (is-authorized-provider) err-unauthorized)
    (let
      (
        (baseline-suit (calculate-suitability avg-temp avg-humidity avg-precip))
      )
      (map-set district-baselines
        { district-id: district-id }
        {
          avg-temperature: avg-temp,
          avg-humidity: avg-humidity,
          avg-precipitation: avg-precip,
          baseline-suitability: baseline-suit
        }
      )
      (ok baseline-suit)
    )
  )
)

;; Read-only Functions
(define-read-only (get-climate-data (district-id (string-ascii 50)) (week uint))
  (map-get? climate-data { district-id: district-id, week: week })
)

(define-read-only (get-district-baseline (district-id (string-ascii 50)))
  (map-get? district-baselines { district-id: district-id })
)

(define-read-only (get-suitability-score (district-id (string-ascii 50)) (week uint))
  (match (map-get? climate-data { district-id: district-id, week: week })
    data (some (get suitability-score data))
    none
  )
)

(define-read-only (get-weekly-history (district-id (string-ascii 50)) (week uint))
  (map-get? district-weekly-history { district-id: district-id, week: week })
)

(define-read-only (is-provider-authorized (provider principal))
  (or 
    (is-eq provider contract-owner)
    (is-some (index-of (var-get authorized-providers) provider))
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; title: vector-suitability-oracle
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

