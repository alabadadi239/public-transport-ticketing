;; Public Transport Ticketing System - Main Contract
;; Handles ticket creation, purchases, route management, and administrative functions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_TICKET_NOT_FOUND (err u101))
(define-constant ERR_INVALID_PRICE (err u102))
(define-constant ERR_INSUFFICIENT_BALANCE (err u103))
(define-constant ERR_ROUTE_NOT_FOUND (err u104))
(define-constant ERR_INVALID_INPUT (err u105))
(define-constant ERR_TICKET_EXPIRED (err u106))
(define-constant ERR_TICKET_ALREADY_USED (err u107))
(define-constant MAX_ROUTES u100)
(define-constant MAX_TICKETS_PER_USER u50)
(define-constant TICKET_VALIDITY_PERIOD u144) ;; blocks (~24 hours)

;; Data Variables
(define-data-var next-ticket-id uint u1)
(define-data-var next-route-id uint u1)
(define-data-var total-revenue uint u0)
(define-data-var system-active bool true)

;; Data Maps
(define-map tickets
  uint
  {
    owner: principal,
    route-id: uint,
    purchase-block: uint,
    expiry-block: uint,
    price-paid: uint,
    is-used: bool,
    validator: (optional principal)
  }
)

(define-map routes
  uint
  {
    name: (string-ascii 64),
    price: uint,
    active: bool,
    created-block: uint,
    description: (string-ascii 128)
  }
)

(define-map user-ticket-count principal uint)
(define-map route-ticket-count uint uint)
(define-map daily-revenue uint uint) ;; block-height => revenue
(define-map authorized-validators principal bool)

;; Read-only functions
(define-read-only (get-ticket (ticket-id uint))
  (map-get? tickets ticket-id)
)

(define-read-only (get-route (route-id uint))
  (map-get? routes route-id)
)

(define-read-only (get-user-ticket-count (user principal))
  (default-to u0 (map-get? user-ticket-count user))
)

(define-read-only (get-route-ticket-count (route-id uint))
  (default-to u0 (map-get? route-ticket-count route-id))
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (get-daily-revenue (block-day uint))
  (default-to u0 (map-get? daily-revenue block-day))
)

(define-read-only (is-ticket-valid (ticket-id uint))
  (match (map-get? tickets ticket-id)
    ticket
    {
      valid: (and 
        (< stacks-block-height (get expiry-block ticket))
        (not (get is-used ticket))
      ),
      expired: (>= stacks-block-height (get expiry-block ticket)),
      used: (get is-used ticket)
    }
    { valid: false, expired: true, used: true }
  )
)

(define-read-only (is-authorized-validator (validator principal))
  (default-to false (map-get? authorized-validators validator))
)

(define-read-only (get-system-status)
  {
    active: (var-get system-active),
    total-tickets: (- (var-get next-ticket-id) u1),
    total-routes: (- (var-get next-route-id) u1),
    total-revenue: (var-get total-revenue)
  }
)

;; Public functions
(define-public (create-route (name (string-ascii 64)) (price uint) (description (string-ascii 128)))
  (let
    (
      (route-id (var-get next-route-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> price u0) ERR_INVALID_PRICE)
    (asserts! (< (len name) u65) ERR_INVALID_INPUT)
    (asserts! (< (len description) u129) ERR_INVALID_INPUT)
    (asserts! (< route-id MAX_ROUTES) ERR_INVALID_INPUT)
    
    (map-set routes route-id {
      name: name,
      price: price,
      active: true,
      created-block: stacks-block-height,
      description: description
    })
    
    (var-set next-route-id (+ route-id u1))
    (ok route-id)
  )
)

(define-public (purchase-ticket (route-id uint))
  (let
    (
      (ticket-id (var-get next-ticket-id))
      (current-count (get-user-ticket-count tx-sender))
      (route-data (unwrap! (map-get? routes route-id) ERR_ROUTE_NOT_FOUND))
      (ticket-price (get price route-data))
      (current-day (/ stacks-block-height u144))
    )
    (asserts! (var-get system-active) ERR_UNAUTHORIZED)
    (asserts! (get active route-data) ERR_ROUTE_NOT_FOUND)
    (asserts! (< current-count MAX_TICKETS_PER_USER) ERR_INVALID_INPUT)
    (asserts! (>= (stx-get-balance tx-sender) ticket-price) ERR_INSUFFICIENT_BALANCE)
    
    ;; Transfer payment
    (try! (stx-transfer? ticket-price tx-sender CONTRACT_OWNER))
    
    ;; Create ticket
    (map-set tickets ticket-id {
      owner: tx-sender,
      route-id: route-id,
      purchase-block: stacks-block-height,
      expiry-block: (+ stacks-block-height TICKET_VALIDITY_PERIOD),
      price-paid: ticket-price,
      is-used: false,
      validator: none
    })
    
    ;; Update counters and revenue
    (map-set user-ticket-count tx-sender (+ current-count u1))
    (map-set route-ticket-count route-id (+ (get-route-ticket-count route-id) u1))
    (var-set total-revenue (+ (var-get total-revenue) ticket-price))
    (map-set daily-revenue current-day (+ (get-daily-revenue current-day) ticket-price))
    (var-set next-ticket-id (+ ticket-id u1))
    
    (ok ticket-id)
  )
)

(define-public (use-ticket (ticket-id uint))
  (let
    (
      (ticket (unwrap! (map-get? tickets ticket-id) ERR_TICKET_NOT_FOUND))
    )
    (asserts! (is-authorized-validator tx-sender) ERR_UNAUTHORIZED)
    (asserts! (< stacks-block-height (get expiry-block ticket)) ERR_TICKET_EXPIRED)
    (asserts! (not (get is-used ticket)) ERR_TICKET_ALREADY_USED)
    
    (map-set tickets ticket-id
      (merge ticket {
        is-used: true,
        validator: (some tx-sender)
      })
    )
    
    (ok true)
  )
)

(define-public (transfer-ticket (ticket-id uint) (recipient principal))
  (let
    (
      (ticket (unwrap! (map-get? tickets ticket-id) ERR_TICKET_NOT_FOUND))
      (current-owner-count (get-user-ticket-count (get owner ticket)))
      (recipient-count (get-user-ticket-count recipient))
    )
    (asserts! (is-eq tx-sender (get owner ticket)) ERR_UNAUTHORIZED)
    (asserts! (< stacks-block-height (get expiry-block ticket)) ERR_TICKET_EXPIRED)
    (asserts! (not (get is-used ticket)) ERR_TICKET_ALREADY_USED)
    (asserts! (< recipient-count MAX_TICKETS_PER_USER) ERR_INVALID_INPUT)
    
    (map-set tickets ticket-id
      (merge ticket { owner: recipient })
    )
    
    ;; Update counters
    (map-set user-ticket-count (get owner ticket) (- current-owner-count u1))
    (map-set user-ticket-count recipient (+ recipient-count u1))
    
    (ok true)
  )
)

;; Administrative functions
(define-public (add-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set authorized-validators validator true)
    (ok true)
  )
)

(define-public (remove-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set authorized-validators validator false)
    (ok true)
  )
)

(define-public (update-route-price (route-id uint) (new-price uint))
  (let
    (
      (route (unwrap! (map-get? routes route-id) ERR_ROUTE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> new-price u0) ERR_INVALID_PRICE)
    
    (map-set routes route-id
      (merge route { price: new-price })
    )
    
    (ok true)
  )
)

(define-public (toggle-route-status (route-id uint))
  (let
    (
      (route (unwrap! (map-get? routes route-id) ERR_ROUTE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set routes route-id
      (merge route { active: (not (get active route)) })
    )
    
    (ok (not (get active route)))
  )
)

(define-public (toggle-system-status)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

(define-public (withdraw-revenue (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= amount (stx-get-balance (as-contract tx-sender))) ERR_INSUFFICIENT_BALANCE)
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (ok true)
  )
)
