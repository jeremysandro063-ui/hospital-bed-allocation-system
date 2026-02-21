;; title: hospital_bed_allocation_system
;; version: 1.0.0
;; summary: Smart contract for Hospital Bed Allocation System

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-BED-OCCUPIED u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-INSUFFICIENT-BEDS u503)

(define-constant CONTRACT-OWNER tx-sender)

(define-data-var total-beds uint u100)
(define-data-var available-beds uint u100)
(define-data-var next-bed-id uint u1)

(define-map beds { bed-id: uint } { bed-number: (string-ascii 10), ward: (string-ascii 20), occupied: bool, patient-id: (string-ascii 50), allocated-at: uint })

(define-map patient-allocations { patient-id: (string-ascii 50) } { bed-id: uint, check-in: uint, check-out: uint, status: (string-ascii 20) })

(define-map ward-inventory { ward-name: (string-ascii 20) } { total: uint, available: uint })

(define-map authorized-staff { staff-address: principal } { role: (string-ascii 20), active: bool })

(define-public (initialize-beds (ward-name (string-ascii 20)) (bed-count uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (> bed-count u0) (err ERR-INVALID-INPUT))
    (map-set ward-inventory { ward-name: ward-name } { total: bed-count, available: bed-count })
    (var-set total-beds (+ (var-get total-beds) bed-count))
    (var-set available-beds (+ (var-get available-beds) bed-count))
    (ok true)
  )
)

(define-public (allocate-bed (patient-id (string-ascii 50)) (ward-name (string-ascii 20)))
  (let (
    (bed-id (var-get next-bed-id))
    (ward-data (map-get? ward-inventory { ward-name: ward-name }))
  )
    (asserts! (is-some ward-data) (err ERR-NOT-FOUND))
    (let (
      (ward-unwrapped (unwrap! ward-data (err ERR-NOT-FOUND)))
      (available-count (get available ward-unwrapped))
    )
      (asserts! (> available-count u0) (err ERR-INSUFFICIENT-BEDS))
      (map-set beds { bed-id: bed-id } { bed-number: "B1", ward: ward-name, occupied: true, patient-id: patient-id, allocated-at: burn-block-height })
      (map-set patient-allocations { patient-id: patient-id } { bed-id: bed-id, check-in: burn-block-height, check-out: u0, status: "active" })
      (map-set ward-inventory { ward-name: ward-name } { total: (get total ward-unwrapped), available: (- available-count u1) })
      (var-set available-beds (- (var-get available-beds) u1))
      (var-set next-bed-id (+ bed-id u1))
      (ok bed-id)
    )
  )
)

(define-public (deallocate-bed (patient-id (string-ascii 50)) (ward-name (string-ascii 20)))
  (let (
    (allocation (map-get? patient-allocations { patient-id: patient-id }))
    (ward-data (map-get? ward-inventory { ward-name: ward-name }))
  )
    (asserts! (is-some allocation) (err ERR-NOT-FOUND))
    (asserts! (is-some ward-data) (err ERR-NOT-FOUND))
    (let (
      (allocation-unwrapped (unwrap! allocation (err ERR-NOT-FOUND)))
      (ward-unwrapped (unwrap! ward-data (err ERR-NOT-FOUND)))
      (available-count (get available ward-unwrapped))
    )
      (map-set patient-allocations { patient-id: patient-id } { bed-id: (get bed-id allocation-unwrapped), check-in: (get check-in allocation-unwrapped), check-out: burn-block-height, status: "discharged" })
      (map-delete beds { bed-id: (get bed-id allocation-unwrapped) })
      (map-set ward-inventory { ward-name: ward-name } { total: (get total ward-unwrapped), available: (+ available-count u1) })
      (var-set available-beds (+ (var-get available-beds) u1))
      (ok true)
    )
  )
)

(define-public (authorize-staff (staff-address principal) (role (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (map-set authorized-staff { staff-address: staff-address } { role: role, active: true })
    (ok true)
  )
)

(define-read-only (get-bed-status (bed-id uint))
  (map-get? beds { bed-id: bed-id })
)

(define-read-only (get-patient-allocation (patient-id (string-ascii 50)))
  (map-get? patient-allocations { patient-id: patient-id })
)

(define-read-only (get-ward-availability (ward-name (string-ascii 20)))
  (map-get? ward-inventory { ward-name: ward-name })
)
