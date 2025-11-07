(define-constant err-bps-range (err u100))
(define-constant err-already-exists (err u409))
(define-constant err-not-found (err u404))
(define-constant err-invalid-period (err u422))

(define-map discounts
  principal
  uint
)
(define-map timed-discounts
  principal
  {
    bps: uint,
    start: uint,
    end: uint,
  }
)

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
      existing
      err-already-exists (begin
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
      existing (begin
        (map-set discounts tx-sender bps)
        (ok bps)
      )
      err-not-found
    )
  )
)

(define-public (unregister-discount)
  (match (map-get? discounts tx-sender)
    existing (begin
      (map-delete discounts tx-sender)
      (ok true)
    )
    err-not-found
  )
)

(define-read-only (get-timed-discount (who principal))
  (map-get? timed-discounts who)
)

(define-read-only (has-timed-discount (who principal))
  (is-some (map-get? timed-discounts who))
)

(define-public (register-timed-discount
    (bps uint)
    (start uint)
    (end uint)
  )
  (begin
    (asserts! (<= bps u10000) err-bps-range)
    (asserts! (<= start end) err-invalid-period)
    (match (map-get? timed-discounts tx-sender)
      existing
      err-already-exists (begin
        (map-set timed-discounts tx-sender {
          bps: bps,
          start: start,
          end: end,
        })
        (ok bps)
      )
    )
  )
)

(define-public (update-timed-discount
    (bps uint)
    (start uint)
    (end uint)
  )
  (begin
    (asserts! (<= bps u10000) err-bps-range)
    (asserts! (<= start end) err-invalid-period)
    (match (map-get? timed-discounts tx-sender)
      existing (begin
        (map-set timed-discounts tx-sender {
          bps: bps,
          start: start,
          end: end,
        })
        (ok bps)
      )
      err-not-found
    )
  )
)

(define-public (clear-timed-discount)
  (match (map-get? timed-discounts tx-sender)
    existing (begin
      (map-delete timed-discounts tx-sender)
      (ok true)
    )
    err-not-found
  )
)

(define-read-only (get-active-timed-discount-bps (who principal))
  (match (map-get? timed-discounts who)
    td (if (and (>= block-height (get start td)) (<= block-height (get end td)))
      (some (get bps td))
      none
    )
    none
  )
)

(define-read-only (quote-amount-with-timed-discount
    (who principal)
    (amount uint)
  )
  (let (
      (bps (default-to u0 (get-active-timed-discount-bps who)))
      (discount (/ (* amount bps) u10000))
    )
    (- amount discount)
  )
)
