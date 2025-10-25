;; discount-registry (Clarity v3) - independent feature, no cross-contract calls

(define-constant err-bps-range (err u100))       ;; invalid basis points
(define-constant err-already-exists (err u409))  ;; conflict: already registered
(define-constant err-not-found (err u404))       ;; not found

(define-map discounts principal uint)

(define-read-only (get-discount (who principal))
  (map-get? discounts who)
)

(define-read-only (has-discount (who principal))
  (is-some (map-get? discounts who))
)

(define-public (register-discount (bps uint))
  (begin
    (asserts! (<= bps u10000) err-bps-range)
    (match (map-get? discounts tx-sender)
      existing err-already-exists
      (begin
        (map-set discounts tx-sender bps)
        (ok bps)
      )
    )
  )
)

(define-public (update-discount (bps uint))
  (begin
    (asserts! (<= bps u10000) err-bps-range)
    (match (map-get? discounts tx-sender)
      existing
        (begin
          (map-set discounts tx-sender bps)
          (ok bps)
        )
      err-not-found
    )
  )
)

(define-public (unregister-discount)
  (match (map-get? discounts tx-sender)
    existing
      (begin
        (map-delete discounts tx-sender)
        (ok true)
      )
    err-not-found
  )
)
