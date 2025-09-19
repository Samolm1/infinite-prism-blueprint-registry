;; infinite-prism-database

;; =========================================
;; Administrative Configuration and Error Management
;; =========================================

;; Central authority designation for protocol governance
(define-constant PROTOCOL-SOVEREIGN tx-sender)

;; System error response catalog
(define-constant ERR-BLUEPRINT-SIZE-VIOLATION (err u304))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u305))
(define-constant ERR-RECIPIENT-VALIDATION-FAILED (err u306))
(define-constant ERR-SOVEREIGN-ONLY-OPERATION (err u307))
(define-constant ERR-ACCESS-PRIVILEGES-DENIED (err u308))
(define-constant ERR-BLUEPRINT-NOT-FOUND (err u301))
(define-constant ERR-BLUEPRINT-DUPLICATE-ENTRY (err u302))
(define-constant ERR-BLUEPRINT-TITLE-INVALID (err u303))

;; =========================================
;; Data Architecture and Registry Storage
;; =========================================

;; Blueprint access control matrix
(define-map access-control-matrix
  { blueprint-hash: uint, accessor-principal: principal }
  { access-granted: bool }
)

;; Total blueprint registry counter mechanism
(define-data-var registry-blueprint-total uint u0)

;; Primary blueprint metadata registry
(define-map blueprint-metadata-registry
  { blueprint-hash: uint }
  {
    title: (string-ascii 64),
    creator: principal,
    size-metric: uint,
    creation-block: uint,
    description: (string-ascii 128),
    tag-collection: (list 10 (string-ascii 32))
  }
)

;; =========================================
;; Internal Verification and Utility Operations
;; =========================================

;; Blueprint existence verification mechanism
(define-private (blueprint-exists-check (blueprint-hash uint))
  (is-some (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }))
)

;; Creator authorization verification process
(define-private (verify-creator-authority (blueprint-hash uint) (creator-principal principal))
  (match (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash })
    blueprint-record (is-eq (get creator blueprint-record) creator-principal)
    false
  )
)

;; Blueprint size metric extraction utility
(define-private (extract-blueprint-size (blueprint-hash uint))
  (default-to u0 
    (get size-metric 
      (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash })
    )
  )
)

;; Tag collection validation processor
(define-private (validate-tag-collection (tag-list (list 10 (string-ascii 32))))
  (and
    (> (len tag-list) u0)
    (<= (len tag-list) u10)
    (is-eq (len (filter validate-single-tag tag-list)) (len tag-list))
  )
)

;; Individual tag validation mechanism
(define-private (validate-single-tag (tag-entry (string-ascii 32)))
  (and 
    (> (len tag-entry) u0)
    (< (len tag-entry) u33)
  )
)

;; Text field validation utility function
(define-private (validate-text-boundaries (text-input (string-ascii 64)) (min-bound uint) (max-bound uint))
  (and 
    (>= (len text-input) min-bound)
    (<= (len text-input) max-bound)
  )
)

;; Registry counter increment and retrieval
(define-private (increment-registry-counter)
  (let ((current-counter-value (var-get registry-blueprint-total)))
    (var-set registry-blueprint-total (+ current-counter-value u1))
    (ok current-counter-value)
  )
)

;; =========================================
;; Public Interface Functions
;; =========================================

;; Blueprint registration entry point
(define-public (create-blueprint-entry (title (string-ascii 64)) (size-metric uint) (description (string-ascii 128)) (tag-collection (list 10 (string-ascii 32))))
  (let
    (
      (next-blueprint-id (+ (var-get registry-blueprint-total) u1))
    )
    ;; Comprehensive input validation sequence
    (asserts! (and (> (len title) u0) (< (len title) u65)) ERR-BLUEPRINT-TITLE-INVALID)
    (asserts! (and (> size-metric u0) (< size-metric u1000000000)) ERR-BLUEPRINT-SIZE-VIOLATION)
    (asserts! (and (> (len description) u0) (< (len description) u129)) ERR-BLUEPRINT-TITLE-INVALID)
    (asserts! (validate-tag-collection tag-collection) ERR-BLUEPRINT-TITLE-INVALID)

    ;; Blueprint metadata registration process
    (map-insert blueprint-metadata-registry
      { blueprint-hash: next-blueprint-id }
      {
        title: title,
        creator: tx-sender,
        size-metric: size-metric,
        creation-block: block-height,
        description: description,
        tag-collection: tag-collection
      }
    )

    ;; Initial access control configuration
    (map-insert access-control-matrix
      { blueprint-hash: next-blueprint-id, accessor-principal: tx-sender }
      { access-granted: true }
    )

    ;; Registry statistics maintenance
    (var-set registry-blueprint-total next-blueprint-id)
    (ok next-blueprint-id)
  )
)

;; Blueprint description retrieval function
(define-public (get-blueprint-description (blueprint-hash uint))
  (let
    (
      (blueprint-record (unwrap! (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }) ERR-BLUEPRINT-NOT-FOUND))
    )
    (ok (get description blueprint-record))
  )
)

;; Access privilege verification interface
(define-public (check-access-privileges (blueprint-hash uint) (accessor-principal principal))
  (let
    (
      (access-record (map-get? access-control-matrix { blueprint-hash: blueprint-hash, accessor-principal: accessor-principal }))
    )
    (ok (is-some access-record))
  )
)

;; Tag collection size calculation
(define-public (calculate-tag-count (blueprint-hash uint))
  (let
    (
      (blueprint-record (unwrap! (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }) ERR-BLUEPRINT-NOT-FOUND))
    )
    (ok (len (get tag-collection blueprint-record)))
  )
)

;; Title validation compliance check
(define-public (validate-title-format (title (string-ascii 64)))
  (ok (and (> (len title) u0) (<= (len title) u64)))
)

;; Blueprint ownership transfer mechanism
(define-public (transfer-blueprint-ownership (blueprint-hash uint) (new-creator principal))
  (let
    (
      (blueprint-record (unwrap! (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }) ERR-BLUEPRINT-NOT-FOUND))
    )
    (asserts! (blueprint-exists-check blueprint-hash) ERR-BLUEPRINT-NOT-FOUND)
    (asserts! (is-eq (get creator blueprint-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)

    ;; Ownership record modification
    (map-set blueprint-metadata-registry
      { blueprint-hash: blueprint-hash }
      (merge blueprint-record { creator: new-creator })
    )
    (ok true)
  )
)

;; Blueprint metadata modification interface
(define-public (update-blueprint-metadata (blueprint-hash uint) (new-title (string-ascii 64)) (new-size-metric uint) (new-description (string-ascii 128)) (new-tag-collection (list 10 (string-ascii 32))))
  (let
    (
      (blueprint-record (unwrap! (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }) ERR-BLUEPRINT-NOT-FOUND))
    )
    ;; Authorization and validation protocols
    (asserts! (blueprint-exists-check blueprint-hash) ERR-BLUEPRINT-NOT-FOUND)
    (asserts! (is-eq (get creator blueprint-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (> (len new-title) u0) (< (len new-title) u65)) ERR-BLUEPRINT-TITLE-INVALID)
    (asserts! (and (> new-size-metric u0) (< new-size-metric u1000000000)) ERR-BLUEPRINT-SIZE-VIOLATION)
    (asserts! (and (> (len new-description) u0) (< (len new-description) u129)) ERR-BLUEPRINT-TITLE-INVALID)
    (asserts! (validate-tag-collection new-tag-collection) ERR-BLUEPRINT-TITLE-INVALID)

    ;; Blueprint record update execution
    (map-set blueprint-metadata-registry
      { blueprint-hash: blueprint-hash }
      (merge blueprint-record { 
        title: new-title, 
        size-metric: new-size-metric, 
        description: new-description, 
        tag-collection: new-tag-collection 
      })
    )
    (ok true)
  )
)

;; Blueprint deletion and cleanup operation
(define-public (remove-blueprint-record (blueprint-hash uint))
  (let
    (
      (blueprint-record (unwrap! (map-get? blueprint-metadata-registry { blueprint-hash: blueprint-hash }) ERR-BLUEPRINT-NOT-FOUND))
    )
    (asserts! (blueprint-exists-check blueprint-hash) ERR-BLUEPRINT-NOT-FOUND)
    (asserts! (is-eq (get creator blueprint-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)

    ;; Blueprint registry cleanup process
    (map-delete blueprint-metadata-registry { blueprint-hash: blueprint-hash })
    (ok true)
  )
)

