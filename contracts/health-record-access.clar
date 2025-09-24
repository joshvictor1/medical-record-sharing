;; Medical Record Sharing - Health Record Access Contract
;; Secure patient-controlled medical record sharing between healthcare providers

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-RECORD-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PERMISSION (err u102))
(define-constant ERR-ACCESS-EXPIRED (err u103))
(define-constant ERR-PROVIDER-NOT-VERIFIED (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-ALREADY-EXISTS (err u106))

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var next-record-id uint u1)
(define-data-var next-access-id uint u1)
(define-data-var total-records uint u0)
(define-data-var total-accesses uint u0)

;; Data Maps
(define-map medical-records
    { record-id: uint }
    {
        patient: principal,
        record-type: (string-ascii 50),
        record-hash: (buff 32),
        created-at: uint,
        updated-at: uint,
        is-active: bool,
        emergency-access: bool
    }
)

(define-map healthcare-providers
    { provider: principal }
    {
        verified: bool,
        license-number: (string-ascii 30),
        specialty: (string-ascii 50),
        institution: (string-ascii 100),
        verification-date: uint
    }
)

(define-map access-permissions
    { access-id: uint }
    {
        patient: principal,
        provider: principal,
        record-id: uint,
        granted-at: uint,
        expires-at: (optional uint),
        access-level: (string-ascii 20),
        is-active: bool,
        purpose: (string-ascii 100)
    }
)

(define-map patient-consents
    { patient: principal, provider: principal }
    {
        consent-given: bool,
        consent-date: uint,
        consent-scope: (string-ascii 100),
        emergency-consent: bool
    }
)

(define-map access-logs
    { access-id: uint, timestamp: uint }
    {
        provider: principal,
        record-id: uint,
        action: (string-ascii 20),
        ip-hash: (optional (buff 32))
    }
)

;; Public Functions

;; Register healthcare provider
(define-public (register-provider
    (license-number (string-ascii 30))
    (specialty (string-ascii 50))
    (institution (string-ascii 100)))
    (begin
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        
        (map-set healthcare-providers
            { provider: tx-sender }
            {
                verified: true,
                license-number: license-number,
                specialty: specialty,
                institution: institution,
                verification-date: block-height
            }
        )
        
        (ok true)
    )
)

;; Create medical record
(define-public (create-medical-record
    (record-type (string-ascii 50))
    (record-hash (buff 32))
    (allow-emergency-access bool))
    (let (
        (record-id (var-get next-record-id))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        
        (map-set medical-records
            { record-id: record-id }
            {
                patient: tx-sender,
                record-type: record-type,
                record-hash: record-hash,
                created-at: block-height,
                updated-at: block-height,
                is-active: true,
                emergency-access: allow-emergency-access
            }
        )
        
        (var-set next-record-id (+ record-id u1))
        (var-set total-records (+ (var-get total-records) u1))
        
        (ok record-id)
    )
)

;; Grant access permission
(define-public (grant-access
    (provider principal)
    (record-id uint)
    (access-level (string-ascii 20))
    (duration-blocks (optional uint))
    (purpose (string-ascii 100)))
    (let (
        (access-id (var-get next-access-id))
        (record (unwrap! (map-get? medical-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
        (provider-info (unwrap! (map-get? healthcare-providers { provider: provider }) ERR-PROVIDER-NOT-VERIFIED))
        (expires-at (match duration-blocks
                       blocks (some (+ block-height blocks))
                       none))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq tx-sender (get patient record)) ERR-NOT-AUTHORIZED)
        (asserts! (get verified provider-info) ERR-PROVIDER-NOT-VERIFIED)
        (asserts! (get is-active record) ERR-RECORD-NOT-FOUND)
        
        (map-set access-permissions
            { access-id: access-id }
            {
                patient: tx-sender,
                provider: provider,
                record-id: record-id,
                granted-at: block-height,
                expires-at: expires-at,
                access-level: access-level,
                is-active: true,
                purpose: purpose
            }
        )
        
        (var-set next-access-id (+ access-id u1))
        
        (ok access-id)
    )
)

;; Revoke access permission
(define-public (revoke-access (access-id uint))
    (let (
        (permission (unwrap! (map-get? access-permissions { access-id: access-id }) ERR-INVALID-PERMISSION))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq tx-sender (get patient permission)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active permission) ERR-INVALID-PERMISSION)
        
        (map-set access-permissions
            { access-id: access-id }
            (merge permission { is-active: false })
        )
        
        (ok true)
    )
)

;; Access medical record
(define-public (access-record (access-id uint) (action (string-ascii 20)))
    (let (
        (permission (unwrap! (map-get? access-permissions { access-id: access-id }) ERR-INVALID-PERMISSION))
        (record (unwrap! (map-get? medical-records { record-id: (get record-id permission) }) ERR-RECORD-NOT-FOUND))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq tx-sender (get provider permission)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active permission) ERR-INVALID-PERMISSION)
        (asserts! (get is-active record) ERR-RECORD-NOT-FOUND)
        
        ;; Check expiration
        (match (get expires-at permission)
            expiry (asserts! (<= block-height expiry) ERR-ACCESS-EXPIRED)
            true
        )
        
        ;; Log access
        (map-set access-logs
            { access-id: access-id, timestamp: block-height }
            {
                provider: tx-sender,
                record-id: (get record-id permission),
                action: action,
                ip-hash: none
            }
        )
        
        (var-set total-accesses (+ (var-get total-accesses) u1))
        
        (ok (get record-hash record))
    )
)

;; Emergency access to medical record
(define-public (emergency-access (record-id uint))
    (let (
        (record (unwrap! (map-get? medical-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
        (provider-info (unwrap! (map-get? healthcare-providers { provider: tx-sender }) ERR-PROVIDER-NOT-VERIFIED))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (get verified provider-info) ERR-PROVIDER-NOT-VERIFIED)
        (asserts! (get emergency-access record) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active record) ERR-RECORD-NOT-FOUND)
        
        ;; Log emergency access
        (map-set access-logs
            { access-id: u0, timestamp: block-height }
            {
                provider: tx-sender,
                record-id: record-id,
                action: "emergency-access",
                ip-hash: none
            }
        )
        
        (var-set total-accesses (+ (var-get total-accesses) u1))
        
        (ok (get record-hash record))
    )
)

;; Update medical record
(define-public (update-record (record-id uint) (new-record-hash (buff 32)))
    (let (
        (record (unwrap! (map-get? medical-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq tx-sender (get patient record)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active record) ERR-RECORD-NOT-FOUND)
        
        (map-set medical-records
            { record-id: record-id }
            (merge record {
                record-hash: new-record-hash,
                updated-at: block-height
            })
        )
        
        (ok true)
    )
)

;; Set patient consent
(define-public (set-consent
    (provider principal)
    (consent-given bool)
    (consent-scope (string-ascii 100))
    (emergency-consent bool))
    (begin
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        
        (map-set patient-consents
            { patient: tx-sender, provider: provider }
            {
                consent-given: consent-given,
                consent-date: block-height,
                consent-scope: consent-scope,
                emergency-consent: emergency-consent
            }
        )
        
        (ok true)
    )
)

;; Deactivate medical record
(define-public (deactivate-record (record-id uint))
    (let (
        (record (unwrap! (map-get? medical-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
    )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq tx-sender (get patient record)) ERR-NOT-AUTHORIZED)
        
        (map-set medical-records
            { record-id: record-id }
            (merge record { is-active: false })
        )
        
        (ok true)
    )
)

;; Emergency pause contract
(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused true)
        (ok true)
    )
)

;; Resume contract
(define-public (resume-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused false)
        (ok true)
    )
)

;; Read-only Functions

;; Get medical record
(define-read-only (get-medical-record (record-id uint))
    (map-get? medical-records { record-id: record-id })
)

;; Get healthcare provider info
(define-read-only (get-provider-info (provider principal))
    (map-get? healthcare-providers { provider: provider })
)

;; Get access permission
(define-read-only (get-access-permission (access-id uint))
    (map-get? access-permissions { access-id: access-id })
)

;; Get patient consent
(define-read-only (get-patient-consent (patient principal) (provider principal))
    (map-get? patient-consents { patient: patient, provider: provider })
)

;; Get access log
(define-read-only (get-access-log (access-id uint) (timestamp uint))
    (map-get? access-logs { access-id: access-id, timestamp: timestamp })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        total-records: (var-get total-records),
        total-accesses: (var-get total-accesses),
        next-record-id: (var-get next-record-id),
        next-access-id: (var-get next-access-id),
        contract-paused: (var-get contract-paused)
    }
)


;; title: health-record-access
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

