;; babycare-registry.clar
;; Registry for mothers, clinics, and appointment lifecycle
;; No cross-contract calls or trait usage

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-constant ERR_UNAUTHORIZED u200)
(define-constant ERR_NOT_INITIALIZED u201)
(define-constant ERR_ALREADY_INITIALIZED u202)
(define-constant ERR_NOT_FOUND u203)
(define-constant ERR_INVALID_STATUS u204)
(define-constant ERR_NOT_VERIFIED u205)
(define-constant ERR_ALREADY_REGISTERED u206)
(define-constant ERR_INACTIVE_CLINIC u207)
(define-constant ERR_COMPLETED u208)

(define-constant STATUS_REQUESTED u0)
(define-constant STATUS_APPROVED u1)
(define-constant STATUS_COMPLETED u2)
(define-constant STATUS_CANCELED u3)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data variables
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-data-var admin (optional principal) none)
(define-data-var next-appointment-id uint u0)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-map mothers
  { account: principal }
  { name: (string-ascii 64), verified: bool, guardian: (optional principal), created-at: uint }
)

(define-map clinics
  { account: principal }
  { name: (string-ascii 64), active: bool, created-at: uint }
)

(define-map appointments
  { id: uint }
  { mother: principal,
    clinic: principal,
    date: uint,
    status: uint,
    notes: (optional (string-ascii 80)),
    created-at: uint,
    updated-at: uint }
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-only queries
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-read-only (get-admin)
  (var-get admin)
)

(define-read-only (get-next-appointment-id)
  (var-get next-appointment-id)
)

(define-read-only (get-mother (who principal))
  (map-get? mothers { account: who })
)

(define-read-only (is-verified-mother (who principal))
  (let ((m (map-get? mothers { account: who })))
    (match m
      mdata (get verified mdata)
      false
    )
  )
)

(define-read-only (get-clinic (who principal))
  (map-get? clinics { account: who })
)

(define-read-only (get-appointment (id uint))
  (map-get? appointments { id: id })
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Admin management
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (init-admin)
  (if (is-none (var-get admin))
      (begin (var-set admin (some tx-sender)) (ok true))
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
;; Mother registry
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (register-mother (name (string-ascii 64)) (guardian (optional principal)))
  (if (is-some (map-get? mothers { account: tx-sender }))
      (err ERR_ALREADY_REGISTERED)
      (begin
        (map-set mothers { account: tx-sender }
          { name: name, verified: false, guardian: guardian, created-at: u0 })
        (ok true)
      )
  )
)

(define-public (verify-mother (who principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (let ((m (map-get? mothers { account: who })))
          (match m
            mdata (begin
                    (map-set mothers { account: who }
                      { name: (get name mdata),
                        verified: true,
                        guardian: (get guardian mdata),
                        created-at: (get created-at mdata) })
                    (ok true)
                  )
            (err ERR_NOT_FOUND)
          )
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Clinic registry
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (register-clinic (who principal) (name (string-ascii 64)))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (begin
          (map-set clinics { account: who } { name: name, active: true, created-at: u0 })
          (ok true)
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

(define-public (deactivate-clinic (who principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (let ((c (map-get? clinics { account: who })))
          (match c
            cdata (begin
                    (map-set clinics { account: who }
                      { name: (get name cdata), active: false, created-at: (get created-at cdata) })
                    (ok true)
                  )
            (err ERR_NOT_FOUND)
          )
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

(define-public (activate-clinic (who principal))
  (let ((current (unwrap! (var-get admin) (err ERR_NOT_INITIALIZED))))
    (if (is-eq current tx-sender)
        (let ((c (map-get? clinics { account: who })))
          (match c
            cdata (begin
                    (map-set clinics { account: who }
                      { name: (get name cdata), active: true, created-at: (get created-at cdata) })
                    (ok true)
                  )
            (err ERR_NOT_FOUND)
          )
        )
        (err ERR_UNAUTHORIZED)
    )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Appointments
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (schedule-appointment (clinic principal) (date uint) (notes (optional (string-ascii 80))))
  (let ((m (map-get? mothers { account: tx-sender })))
    (match m
      mdata (if (not (get verified mdata))
                (err ERR_NOT_VERIFIED)
                (let ((c (map-get? clinics { account: clinic })))
                  (match c
                    cdata (if (not (get active cdata))
                              (err ERR_INACTIVE_CLINIC)
                              (let ((new-id (+ (var-get next-appointment-id) u1)))
                                (begin
                                  (map-set appointments { id: new-id }
                                    { mother: tx-sender,
                                      clinic: clinic,
                                      date: date,
                                      status: STATUS_REQUESTED,
                                      notes: notes,
                                      created-at: new-id,
                                      updated-at: new-id })
                                  (var-set next-appointment-id new-id)
                                  (ok new-id)
                                )
                              )
                    )
                    (err ERR_NOT_FOUND)
                  )
                )
      )
      (err ERR_NOT_FOUND)
    )
  )
)

(define-public (approve-appointment (id uint))
  (let ((appt (map-get? appointments { id: id })))
    (match appt
      a (if (not (is-eq (get clinic a) tx-sender))
            (err ERR_UNAUTHORIZED)
            (if (is-eq (get status a) STATUS_REQUESTED)
                (begin
                  (map-set appointments { id: id }
                    { mother: (get mother a),
                      clinic: (get clinic a),
                      date: (get date a),
                      status: STATUS_APPROVED,
                      notes: (get notes a),
                      created-at: (get created-at a),
                      updated-at: (+ (get updated-at a) u1) })
                  (ok true)
                )
                (err ERR_INVALID_STATUS)
            )
      )
      (err ERR_NOT_FOUND)
    )
  )
)

(define-public (complete-appointment (id uint))
  (let ((appt (map-get? appointments { id: id })))
    (match appt
      a (if (not (is-eq (get clinic a) tx-sender))
            (err ERR_UNAUTHORIZED)
            (if (is-eq (get status a) STATUS_APPROVED)
                (begin
                  (map-set appointments { id: id }
                    { mother: (get mother a),
                      clinic: (get clinic a),
                      date: (get date a),
                      status: STATUS_COMPLETED,
                      notes: (get notes a),
                      created-at: (get created-at a),
                      updated-at: (+ (get updated-at a) u1) })
                  (ok true)
                )
                (err ERR_INVALID_STATUS)
            )
      )
      (err ERR_NOT_FOUND)
    )
  )
)

(define-public (cancel-appointment (id uint))
  (let ((appt (map-get? appointments { id: id })))
    (match appt
      a (if (is-eq (get status a) STATUS_COMPLETED)
            (err ERR_COMPLETED)
            (if (or (is-eq (get mother a) tx-sender) (is-eq (get clinic a) tx-sender))
                (begin
                  (map-set appointments { id: id }
                    { mother: (get mother a),
                      clinic: (get clinic a),
                      date: (get date a),
                      status: STATUS_CANCELED,
                      notes: (get notes a),
                      created-at: (get created-at a),
                      updated-at: (+ (get updated-at a) u1) })
                  (ok true)
                )
                (err ERR_UNAUTHORIZED)
            )
      )
      (err ERR_NOT_FOUND)
    )
  )
)
