;; Cadence Chain Registry

;; Engineered for distributed ownership and collaborative curation of digital sound resources
;; Implements comprehensive access control with multi-tier permission systems

;; CONTRACT ADMINISTRATOR CONFIGURATION
(define-constant VAULT-SOVEREIGN tx-sender)

;; SYSTEM STATE TRACKERS
(define-data-var sonic-asset-sequence uint u0)
(define-data-var playlist-sequence-tracker uint u0)

;; OPERATIONAL STATUS CONSTANTS
(define-constant STATUS-INVALID-LENGTH-PARAMS (err u304))
(define-constant STATUS-RESOURCE-UNAVAILABLE (err u301))
(define-constant STATUS-RESOURCE-CONFLICT (err u302))
(define-constant STATUS-INVALID-IDENTIFIER (err u303))
(define-constant STATUS-ACCESS-DENIED (err u305))
(define-constant STATUS-AUTHORIZATION-FAILED (err u306))
(define-constant STATUS-RESTRICTED-OPERATION (err u307))
(define-constant STATUS-FORBIDDEN-ACTION (err u308))

;; SONIC ASSET REPOSITORY
(define-map sonic-asset-vault
    {asset-identifier: uint}
    {
        asset-title: (string-ascii 64),
        originator: (string-ascii 32),
        current-guardian: principal,
        duration-ticks: uint,
        inception-height: uint,
        genre-classification: (string-ascii 32),
        metadata-tags: (list 8 (string-ascii 24))
    }
)

;; PERMISSION CONTROL MATRIX
(define-map guardian-permission-matrix
    {asset-identifier: uint, authorized-user: principal}
    {permission-granted: bool}
)

;; CURATORIAL COLLECTION TRACKER
(define-map curator-collection-registry
    {curator: principal}
    {most-recent-collection: uint}
)

;; COLLECTION METADATA STORAGE
(define-map curatorial-collections
    {collection-owner: principal, collection-sequence: uint}
    {
        collection-name: (string-ascii 64),
        collection-summary: (string-ascii 128),
        genesis-timestamp: uint,
        last-modified: uint,
        contained-assets: uint,
        open-access: bool
    }
)

;; COLLECTION MEMBERSHIP MAPPING
(define-map collection-membership
    {collection-owner: principal, collection-sequence: uint, member-asset: uint}
    {
        membership-timestamp: uint,
        ordering-position: uint
    }
)

;; ACCESS AUDIT TRAIL
(define-map permission-audit-log
    {asset-identifier: uint, permission-grantor: principal, permission-recipient: principal}
    {
        authorization-timestamp: uint,
        withdrawal-timestamp: uint,
        status-active: bool
    }
)

;; USER EVALUATION SYSTEM
(define-map asset-evaluation-records
    {asset-identifier: uint, evaluator: principal}
    {
        rating-value: uint,
        evaluation-notes: (optional (string-ascii 256)),
        last-update: uint,
        original-timestamp: uint
    }
)

;; EVALUATION STATISTICS AGGREGATOR
(define-map evaluation-statistics
    {asset-identifier: uint}
    {
        total-evaluations: uint,
        recent-evaluation-time: uint
    }
)

;; THEMATIC COMPILATION STORAGE
(define-map thematic-compilations
    {compilation-key: uint}
    {
        compilation-title: (string-ascii 64),
        compilation-description: (string-ascii 256),
        compilation-orchestrator: principal,
        thematic-focus: (string-ascii 32),
        creation-timestamp: uint,
        update-timestamp: uint,
        asset-count: uint,
        collaborative-mode: bool
    }
)

;; COMPILATION PARTICIPATION MAPPING
(define-map compilation-participants
    {compilation-key: uint, participant-address: principal}
    {
        participation-status: bool,
        participation-timestamp: uint,
        orchestrator-privileges: bool
    }
)

;; COMPILATION CONTENT REGISTRY
(define-map compilation-asset-registry
    {compilation-key: uint, included-asset: uint}
    {
        contributor: principal,
        inclusion-timestamp: uint
    }
)

;; UTILITY FUNCTION: ASSET EXISTENCE VERIFICATION
(define-private (verify-asset-presence (target-asset uint))
    (is-some (map-get? sonic-asset-vault {asset-identifier: target-asset}))
)

;; UTILITY FUNCTION: GUARDIAN STATUS VERIFICATION
(define-private (verify-guardian-status (target-asset uint) (candidate-guardian principal))
    (match (map-get? sonic-asset-vault {asset-identifier: target-asset})
        asset-record (is-eq (get current-guardian asset-record) candidate-guardian)
        false
    )
)

;; UTILITY FUNCTION: ASSET DURATION RETRIEVAL
(define-private (extract-asset-duration (target-asset uint))
    (default-to u0 
        (get duration-ticks 
            (map-get? sonic-asset-vault {asset-identifier: target-asset})
        )
    )
)

;; UTILITY FUNCTION: METADATA TAG VALIDATION
(define-private (validate-metadata-tag (tag-content (string-ascii 24)))
    (and 
        (> (len tag-content) u0)
        (< (len tag-content) u25)
    )
)

;; UTILITY FUNCTION: TAG COLLECTION VALIDATION
(define-private (validate-tag-collection (tag-set (list 8 (string-ascii 24))))
    (and
        (> (len tag-set) u0)
        (<= (len tag-set) u8)
        (is-eq (len (filter validate-metadata-tag tag-set)) (len tag-set))
    )
)

;; UTILITY FUNCTION: RECENT COLLECTION IDENTIFIER RETRIEVAL
(define-private (fetch-recent-collection-id (target-curator principal))
    (get most-recent-collection (default-to {most-recent-collection: u0} 
        (map-get? curator-collection-registry {curator: target-curator})))
)

;; UTILITY FUNCTION: ASSET IDENTIFIER PACKAGING
(define-private (package-asset-identifier (target-asset uint))
    {asset-identifier: target-asset}
)

;; UTILITY FUNCTION: COMPILATION ASSET ADDITION
(define-private (process-compilation-addition (asset-data {asset-identifier: uint}))
    (let
        ((target-asset (get asset-identifier asset-data)))
        (and 
            (verify-asset-presence target-asset)
            (map-insert compilation-asset-registry
                {compilation-key: (var-get playlist-sequence-tracker), included-asset: target-asset}
                {
                    contributor: tx-sender,
                    inclusion-timestamp: block-height
                }
            )
        )
    )
)

;; PRIMARY FUNCTION: SONIC ASSET REGISTRATION
(define-public (register-sonic-asset 
        (asset-title (string-ascii 64))
        (originator (string-ascii 32))
        (duration-ticks uint)
        (genre-classification (string-ascii 32))
        (metadata-tags (list 8 (string-ascii 24)))
    )
    (let
        ((fresh-asset-id (+ (var-get sonic-asset-sequence) u1)))

        (asserts! (and (> (len asset-title) u0) (< (len asset-title) u65)) STATUS-INVALID-IDENTIFIER)
        (asserts! (and (> (len originator) u0) (< (len originator) u33)) STATUS-INVALID-IDENTIFIER)
        (asserts! (and (> duration-ticks u0) (< duration-ticks u10000)) STATUS-INVALID-LENGTH-PARAMS)
        (asserts! (and (> (len genre-classification) u0) (< (len genre-classification) u33)) STATUS-INVALID-IDENTIFIER)
        (asserts! (validate-tag-collection metadata-tags) STATUS-INVALID-IDENTIFIER)

        (map-insert sonic-asset-vault
            {asset-identifier: fresh-asset-id}
            {
                asset-title: asset-title,
                originator: originator,
                current-guardian: tx-sender,
                duration-ticks: duration-ticks,
                inception-height: block-height,
                genre-classification: genre-classification,
                metadata-tags: metadata-tags
            }
        )

        (map-insert guardian-permission-matrix
            {asset-identifier: fresh-asset-id, authorized-user: tx-sender}
            {permission-granted: true}
        )

        (var-set sonic-asset-sequence fresh-asset-id)
        (ok fresh-asset-id)
    )
)

;; PRIMARY FUNCTION: ASSET REMOVAL FROM VAULT
(define-public (remove-sonic-asset (target-asset uint))
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE)))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (is-eq (get current-guardian asset-record) tx-sender) STATUS-ACCESS-DENIED)

        (map-delete sonic-asset-vault {asset-identifier: target-asset})
        (map-delete guardian-permission-matrix {asset-identifier: target-asset, authorized-user: tx-sender})
        (ok true)
    )
)

;; PRIMARY FUNCTION: GUARDIANSHIP TRANSFER PROTOCOL
(define-public (transfer-asset-guardianship (target-asset uint) (successor-guardian principal))
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE)))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (is-eq (get current-guardian asset-record) tx-sender) STATUS-ACCESS-DENIED)

        (map-set sonic-asset-vault
            {asset-identifier: target-asset}
            (merge asset-record {current-guardian: successor-guardian})
        )
        (ok true)
    )
)

;; PRIMARY FUNCTION: ASSET METADATA MODIFICATION
(define-public (modify-asset-metadata 
        (target-asset uint) 
        (revised-title (string-ascii 64)) 
        (revised-duration uint) 
        (revised-genre (string-ascii 32)) 
        (revised-tags (list 8 (string-ascii 24)))
    )
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE)))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (is-eq (get current-guardian asset-record) tx-sender) STATUS-ACCESS-DENIED)
        (asserts! (and (> (len revised-title) u0) (< (len revised-title) u65)) STATUS-INVALID-IDENTIFIER)
        (asserts! (and (> revised-duration u0) (< revised-duration u10000)) STATUS-INVALID-LENGTH-PARAMS)
        (asserts! (and (> (len revised-genre) u0) (< (len revised-genre) u33)) STATUS-INVALID-IDENTIFIER)
        (asserts! (validate-tag-collection revised-tags) STATUS-INVALID-IDENTIFIER)

        (map-set sonic-asset-vault
            {asset-identifier: target-asset}
            (merge asset-record {
                asset-title: revised-title,
                duration-ticks: revised-duration,
                genre-classification: revised-genre,
                metadata-tags: revised-tags
            })
        )
        (ok true)
    )
)

;; PRIMARY FUNCTION: COLLECTION ASSET INTEGRATION
(define-public (integrate-asset-to-collection 
        (collection-sequence uint)
        (target-asset uint)
    )
    (let
        ((collection-record (unwrap! (map-get? curatorial-collections {collection-owner: tx-sender, collection-sequence: collection-sequence}) STATUS-RESOURCE-UNAVAILABLE))
         (asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE))
         (permission-status (default-to {permission-granted: false} (map-get? guardian-permission-matrix {asset-identifier: target-asset, authorized-user: tx-sender}))))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (or 
                    (is-eq (get current-guardian asset-record) tx-sender)
                    (get permission-granted permission-status)
                  ) 
                STATUS-AUTHORIZATION-FAILED)

        (asserts! (is-none (map-get? collection-membership {collection-owner: tx-sender, collection-sequence: collection-sequence, member-asset: target-asset})) 
                 STATUS-RESOURCE-CONFLICT)

        (ok true)
    )
)

;; PRIMARY FUNCTION: PERMISSION AUTHORIZATION PROTOCOL
(define-public (authorize-asset-access 
        (target-asset uint)
        (beneficiary principal)
    )
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE)))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (is-eq (get current-guardian asset-record) tx-sender) STATUS-ACCESS-DENIED)
        (asserts! (not (is-eq tx-sender beneficiary)) STATUS-INVALID-IDENTIFIER)

        (asserts! (is-none (map-get? guardian-permission-matrix {asset-identifier: target-asset, authorized-user: beneficiary})) 
                 STATUS-RESOURCE-CONFLICT)

        (map-insert guardian-permission-matrix
            {asset-identifier: target-asset, authorized-user: beneficiary}
            {permission-granted: true}
        )

        (map-insert permission-audit-log
            {asset-identifier: target-asset, permission-grantor: tx-sender, permission-recipient: beneficiary}
            {
                authorization-timestamp: block-height,
                withdrawal-timestamp: u0,
                status-active: true
            }
        )

        (ok true)
    )
)

;; PRIMARY FUNCTION: PERMISSION WITHDRAWAL PROTOCOL
(define-public (withdraw-asset-access 
        (target-asset uint)
        (target-beneficiary principal)
    )
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE))
         (audit-record (unwrap! (map-get? permission-audit-log {asset-identifier: target-asset, permission-grantor: tx-sender, permission-recipient: target-beneficiary}) STATUS-RESOURCE-UNAVAILABLE)))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (is-eq (get current-guardian asset-record) tx-sender) STATUS-ACCESS-DENIED)
        (asserts! (get status-active audit-record) STATUS-AUTHORIZATION-FAILED)

        (ok true)
    )
)

;; PRIMARY FUNCTION: ASSET EVALUATION SUBMISSION
(define-public (submit-asset-evaluation 
        (target-asset uint)
        (rating-value uint)
        (evaluation-notes (optional (string-ascii 256)))
    )
    (let
        ((asset-record (unwrap! (map-get? sonic-asset-vault {asset-identifier: target-asset}) STATUS-RESOURCE-UNAVAILABLE))
         (permission-status (default-to {permission-granted: false} (map-get? guardian-permission-matrix {asset-identifier: target-asset, authorized-user: tx-sender})))
         (existing-evaluation (map-get? asset-evaluation-records {asset-identifier: target-asset, evaluator: tx-sender})))

        (asserts! (verify-asset-presence target-asset) STATUS-RESOURCE-UNAVAILABLE)
        (asserts! (or 
                    (is-eq (get current-guardian asset-record) tx-sender)
                    (get permission-granted permission-status)
                  ) 
                STATUS-AUTHORIZATION-FAILED)
        (asserts! (and (>= rating-value u1) (<= rating-value u5)) STATUS-INVALID-IDENTIFIER)

        (if (is-some evaluation-notes)
            (asserts! (and 
                        (> (len (default-to "" evaluation-notes)) u0) 
                        (< (len (default-to "" evaluation-notes)) u257)
                      ) 
                    STATUS-INVALID-IDENTIFIER)
            true
        )

        (if (is-some existing-evaluation)
            (map-set asset-evaluation-records
                {asset-identifier: target-asset, evaluator: tx-sender}
                {
                    rating-value: rating-value,
                    evaluation-notes: evaluation-notes,
                    last-update: block-height,
                    original-timestamp: (get original-timestamp (unwrap! existing-evaluation STATUS-RESOURCE-UNAVAILABLE))
                }
            )
            (map-insert asset-evaluation-records
                {asset-identifier: target-asset, evaluator: tx-sender}
                {
                    rating-value: rating-value,
                    evaluation-notes: evaluation-notes,
                    last-update: block-height,
                    original-timestamp: block-height
                }
            )
        )

        (match (map-get? evaluation-statistics {asset-identifier: target-asset})
            current-stats (map-set evaluation-statistics
                {asset-identifier: target-asset}
                (merge current-stats {
                    total-evaluations: (if (is-some existing-evaluation) 
                                      (get total-evaluations current-stats) 
                                      (+ (get total-evaluations current-stats) u1)),
                    recent-evaluation-time: block-height
                })
            )
            (map-insert evaluation-statistics
                {asset-identifier: target-asset}
                {
                    total-evaluations: u1,
                    recent-evaluation-time: block-height
                }
            )
        )

        (ok true)
    )
)

;; PRIMARY FUNCTION: THEMATIC COMPILATION ORCHESTRATION
(define-public (orchestrate-thematic-compilation
        (compilation-title (string-ascii 64))
        (compilation-description (string-ascii 256))
        (thematic-focus (string-ascii 32))
        (foundational-assets (list 20 uint))
        (collaborative-mode bool)
    )
    (let
        ((fresh-compilation-id (+ (var-get playlist-sequence-tracker) u1))
         (verified-assets (filter verify-asset-presence foundational-assets)))

        (asserts! (and (> (len compilation-title) u0) (< (len compilation-title) u65)) STATUS-INVALID-IDENTIFIER)
        (asserts! (and (> (len compilation-description) u0) (< (len compilation-description) u257)) STATUS-INVALID-IDENTIFIER)
        (asserts! (and (> (len thematic-focus) u0) (< (len thematic-focus) u33)) STATUS-INVALID-IDENTIFIER)

        (map-insert compilation-participants
            {compilation-key: fresh-compilation-id, participant-address: tx-sender}
            {
                participation-status: true,
                participation-timestamp: block-height,
                orchestrator-privileges: true
            }
        )

        (map process-compilation-addition (map package-asset-identifier verified-assets))

        (var-set playlist-sequence-tracker fresh-compilation-id)

        (ok fresh-compilation-id)
    )
)

;; QUERY FUNCTION: ASSET VAULT STATUS VERIFICATION
(define-read-only (check-asset-vault-status (target-asset uint))
    (verify-asset-presence target-asset)
)

;; QUERY FUNCTION: GUARDIAN AUTHORITY VERIFICATION
(define-read-only (check-guardian-authority (target-asset uint) (candidate principal))
    (verify-guardian-status target-asset candidate)
)

;; QUERY FUNCTION: ASSET DURATION INQUIRY
(define-read-only (inquire-asset-duration (target-asset uint))
    (extract-asset-duration target-asset)
)

;; QUERY FUNCTION: PERMISSION STATUS VERIFICATION
(define-read-only (verify-permission-status (target-asset uint) (inquirer principal))
    (default-to false 
        (get permission-granted 
            (map-get? guardian-permission-matrix {asset-identifier: target-asset, authorized-user: inquirer})
        )
    )
)

;; QUERY FUNCTION: ASSET VAULT RETRIEVAL
(define-read-only (retrieve-asset-vault-data (target-asset uint))
    (map-get? sonic-asset-vault {asset-identifier: target-asset})
)

;; QUERY FUNCTION: EVALUATION STATISTICS INQUIRY
(define-read-only (inquire-evaluation-statistics (target-asset uint))
    (map-get? evaluation-statistics {asset-identifier: target-asset})
)

;; QUERY FUNCTION: COMPILATION DATA RETRIEVAL
(define-read-only (retrieve-compilation-data (compilation-key uint))
    (map-get? thematic-compilations {compilation-key: compilation-key})
)

;; QUERY FUNCTION: CURRENT ASSET SEQUENCE
(define-read-only (current-asset-sequence)
    (var-get sonic-asset-sequence)
)

;; QUERY FUNCTION: CURRENT COMPILATION SEQUENCE
(define-read-only (current-compilation-sequence)
    (var-get playlist-sequence-tracker)
)

