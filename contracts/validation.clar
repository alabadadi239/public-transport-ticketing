;; Public Transport Validation System - Validation Contract
;; Manages ticket validation, usage tracking, and validator operations

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_VALIDATION_NOT_FOUND (err u201))
(define-constant ERR_INVALID_INPUT (err u202))
(define-constant ERR_VALIDATOR_NOT_FOUND (err u203))
(define-constant ERR_VALIDATION_EXPIRED (err u204))
(define-constant ERR_ALREADY_VALIDATED (err u205))
(define-constant MAX_VALIDATIONS_PER_BLOCK u50)
(define-constant VALIDATION_WINDOW u10) ;; blocks

;; Data Variables
(define-data-var next-validation-id uint u1)
(define-data-var total-validations uint u0)
(define-data-var validation-system-active bool true)

;; Data Maps
(define-map validations
  uint
  {
    ticket-id: uint,
    validator: principal,
    validation-block: uint,
    route-id: uint,
    passenger: principal,
    status: (string-ascii 16)
  }
)

(define-map validator-profiles
  principal
  {
    name: (string-ascii 64),
    active: bool,
    total-validations: uint,
    registration-block: uint,
    route-assignments: (list 10 uint)
  }
)

(define-map ticket-validations uint uint) ;; ticket-id => validation-id
(define-map block-validation-count uint uint) ;; block-height => count
(define-map validator-daily-stats
  { validator: principal, day: uint }
  { validations: uint, unique-passengers: uint }
)
(define-map route-usage-stats
  { route-id: uint, day: uint }
  { total-validations: uint, unique-validators: uint }
)

;; Read-only functions
(define-read-only (get-validation (validation-id uint))
  (map-get? validations validation-id)
)

(define-read-only (get-validator-profile (validator principal))
  (map-get? validator-profiles validator)
)

(define-read-only (get-ticket-validation (ticket-id uint))
  (match (map-get? ticket-validations ticket-id)
    validation-id (map-get? validations validation-id)
    none
  )
)

(define-read-only (get-block-validation-count (block-number uint))
  (default-to u0 (map-get? block-validation-count block-number))
)

(define-read-only (get-validator-daily-stats (validator principal) (day uint))
  (default-to 
    { validations: u0, unique-passengers: u0 }
    (map-get? validator-daily-stats { validator: validator, day: day })
  )
)

(define-read-only (get-route-usage-stats (route-id uint) (day uint))
  (default-to 
    { total-validations: u0, unique-validators: u0 }
    (map-get? route-usage-stats { route-id: route-id, day: day })
  )
)

(define-read-only (get-validation-system-status)
  {
    active: (var-get validation-system-active),
    total-validations: (var-get total-validations),
    current-block: stacks-block-height,
    validations-this-block: (get-block-validation-count stacks-block-height)
  }
)

(define-read-only (is-validator-active (validator principal))
  (match (map-get? validator-profiles validator)
    profile (get active profile)
    false
  )
)

(define-read-only (can-validate-route (validator principal) (route-id uint))
  (match (map-get? validator-profiles validator)
    profile
    (and 
      (get active profile)
      (is-some (index-of (get route-assignments profile) route-id))
    )
    false
  )
)

;; Public functions
(define-public (register-validator (validator principal) (name (string-ascii 64)) (routes (list 10 uint)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< (len name) u65) ERR_INVALID_INPUT)
    (asserts! (<= (len routes) u10) ERR_INVALID_INPUT)
    
    (map-set validator-profiles validator {
      name: name,
      active: true,
      total-validations: u0,
      registration-block: stacks-block-height,
      route-assignments: routes
    })
    
    (ok true)
  )
)

(define-public (validate-ticket (ticket-id uint) (route-id uint) (passenger principal))
  (let
    (
      (validation-id (var-get next-validation-id))
      (current-block-count (get-block-validation-count stacks-block-height))
      (validator-profile (unwrap! (map-get? validator-profiles tx-sender) ERR_VALIDATOR_NOT_FOUND))
      (current-day (/ stacks-block-height u144))
    )
    (asserts! (var-get validation-system-active) ERR_UNAUTHORIZED)
    (asserts! (get active validator-profile) ERR_UNAUTHORIZED)
    (asserts! (can-validate-route tx-sender route-id) ERR_UNAUTHORIZED)
    (asserts! (< current-block-count MAX_VALIDATIONS_PER_BLOCK) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? ticket-validations ticket-id)) ERR_ALREADY_VALIDATED)
    
    ;; Create validation record
    (map-set validations validation-id {
      ticket-id: ticket-id,
      validator: tx-sender,
      validation-block: stacks-block-height,
      route-id: route-id,
      passenger: passenger,
      status: "validated"
    })
    
    ;; Update mappings and counters
    (map-set ticket-validations ticket-id validation-id)
    (map-set block-validation-count stacks-block-height (+ current-block-count u1))
    
    ;; Update validator profile
    (map-set validator-profiles tx-sender
      (merge validator-profile {
        total-validations: (+ (get total-validations validator-profile) u1)
      })
    )
    
    ;; Update daily statistics
    (let
      (
        (current-validator-stats (get-validator-daily-stats tx-sender current-day))
        (current-route-stats (get-route-usage-stats route-id current-day))
      )
      (map-set validator-daily-stats 
        { validator: tx-sender, day: current-day }
        {
          validations: (+ (get validations current-validator-stats) u1),
          unique-passengers: (+ (get unique-passengers current-validator-stats) u1)
        }
      )
      
      (map-set route-usage-stats 
        { route-id: route-id, day: current-day }
        {
          total-validations: (+ (get total-validations current-route-stats) u1),
          unique-validators: (+ (get unique-validators current-route-stats) u1)
        }
      )
    )
    
    ;; Update global counters
    (var-set total-validations (+ (var-get total-validations) u1))
    (var-set next-validation-id (+ validation-id u1))
    
    (ok validation-id)
  )
)

(define-public (invalidate-validation (validation-id uint))
  (let
    (
      (validation (unwrap! (map-get? validations validation-id) ERR_VALIDATION_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq (get status validation) "invalidated")) ERR_ALREADY_VALIDATED)
    
    (map-set validations validation-id
      (merge validation { status: "invalidated" })
    )
    
    (ok true)
  )
)

(define-public (update-validator-routes (validator principal) (new-routes (list 10 uint)))
  (let
    (
      (profile (unwrap! (map-get? validator-profiles validator) ERR_VALIDATOR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= (len new-routes) u10) ERR_INVALID_INPUT)
    
    (map-set validator-profiles validator
      (merge profile { route-assignments: new-routes })
    )
    
    (ok true)
  )
)

(define-public (toggle-validator-status (validator principal))
  (let
    (
      (profile (unwrap! (map-get? validator-profiles validator) ERR_VALIDATOR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set validator-profiles validator
      (merge profile { active: (not (get active profile)) })
    )
    
    (ok (not (get active profile)))
  )
)

(define-public (toggle-validation-system)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set validation-system-active (not (var-get validation-system-active)))
    (ok (var-get validation-system-active))
  )
)

;; Batch validation function
(define-public (batch-validate-tickets (ticket-data (list 10 { ticket-id: uint, route-id: uint, passenger: principal })))
  (let
    (
      (validator-profile (unwrap! (map-get? validator-profiles tx-sender) ERR_VALIDATOR_NOT_FOUND))
    )
    (asserts! (var-get validation-system-active) ERR_UNAUTHORIZED)
    (asserts! (get active validator-profile) ERR_UNAUTHORIZED)
    (asserts! (<= (len ticket-data) u10) ERR_INVALID_INPUT)
    
    (ok (map process-single-validation ticket-data))
  )
)

;; Private functions
(define-private (process-single-validation (ticket-info { ticket-id: uint, route-id: uint, passenger: principal }))
  (validate-ticket 
    (get ticket-id ticket-info) 
    (get route-id ticket-info) 
    (get passenger ticket-info)
  )
)
