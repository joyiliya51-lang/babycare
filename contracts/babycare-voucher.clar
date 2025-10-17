;; babycare-voucher.clar
;; Tokenized Prenatal Care Vouchers (self-contained fungible-like logic)
;; No cross-contract calls or trait usage

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants (error codes and status flags)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-constant ERR_UNAUTHORIZED u100)
(define-constant ERR_NOT_INITIALIZED u101)
(define-constant ERR_ALREADY_INITIALIZED u102)
(define-constant ERR_NOT_WHITELISTED u103)
(define-constant ERR_INSUFFICIENT_BALANCE u104)
(define-constant ERR_PAUSED u105)
(define-constant ERR_INVALID_AMOUNT u106)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data variables
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Admin is optional until initialized via `init-admin`.
(define-data-var admin (optional principal) none)

;; Pause flag for transfers and redemptions.
(define-data-var paused bool false)

;; Total supply of vouchers in existence.
(define-data-var total-supply uint u0)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Track balances per principal.
(define-map balances { account: principal } uint)

;; Whitelist of eligible mothers who can receive freshly minted vouchers.
(define-map mothers { account: principal } bool)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-only helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-read-only (get-admin)
  (var-get admin)
)

(define-read-only (is-admin (who principal))
  (match (var-get admin)
    admin-p (is-eq admin-p who)
    false
  )
)

(define-read-only (is-paused)
  (var-get paused)
)

(define-read-only (is-mother (who principal))
  (default-to false (map-get? mothers { account: who }))
)

(define-read-only (get-balance (who principal))
  (default-to u0 (map-get? balances { account: who }))
)

(define-read-only (get-total-supply)
  (var-get total-supply)
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Admin management
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (init-admin)
  (if (is-none (var-get admin))
      (begin
        (var-set admin (some tx-sender))
        (ok true)
      )
      (err ERR_ALREADY_INITIALIZED)
  )
)

(define-public (set-admin (new-admin principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin (var-set admin (some new-admin)) (ok true))
        (err ERR_UNAUTHORIZED)
    )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Whitelist management
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (add-mother (who principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin
          (map-set mothers { account: who } true)
          (ok true)
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

(define-public (remove-mother (who principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin
          (map-delete mothers { account: who })
          (ok true)
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Voucher mechanics
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Mint vouchers to a whitelisted mother. Allowed only by admin.
(define-public (mint-to (to principal) (amount uint))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (if (<= amount u0)
            (err ERR_INVALID_AMOUNT)
            (if (not (default-to false (map-get? mothers { account: to })))
                (err ERR_NOT_WHITELISTED)
                (let ((to-bal (default-to u0 (map-get? balances { account: to }))))
                  (begin
                    (map-set balances { account: to } (+ to-bal amount))
                    (var-set total-supply (+ (var-get total-supply) amount))
                    (ok true)
                  )
                )
            )
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

;; Transfer vouchers from tx-sender to `to`. Blocked when paused.
(define-public (transfer (amount uint) (to principal))
  (if (var-get paused)
      (err ERR_PAUSED)
      (if (<= amount u0)
          (err ERR_INVALID_AMOUNT)
          (let (
                (from tx-sender)
                (from-bal (default-to u0 (map-get? balances { account: tx-sender })))
               )
            (if (< from-bal amount)
                (err ERR_INSUFFICIENT_BALANCE)
                (let ((to-bal (default-to u0 (map-get? balances { account: to }))))
                  (begin
                    (map-set balances { account: from } (- from-bal amount))
                    (map-set balances { account: to } (+ to-bal amount))
                    (ok true)
                  )
                )
            )
          )
      )
  )
)

;; Redeem (burn) vouchers from tx-sender. Blocked when paused.
(define-public (redeem (amount uint))
  (if (var-get paused)
      (err ERR_PAUSED)
      (if (<= amount u0)
          (err ERR_INVALID_AMOUNT)
          (let ((bal (default-to u0 (map-get? balances { account: tx-sender }))))
            (if (< bal amount)
                (err ERR_INSUFFICIENT_BALANCE)
                (begin
                  (map-set balances { account: tx-sender } (- bal amount))
                  (var-set total-supply (- (var-get total-supply) amount))
                  (ok true)
                )
            )
          )
      )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Emergency controls
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (pause)
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin (var-set paused true) (ok true))
        (err ERR_UNAUTHORIZED)
    )
  )
)

(define-public (unpause)
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin (var-set paused false) (ok true))
        (err ERR_UNAUTHORIZED)
    )
  )
)
