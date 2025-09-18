;; ClarinetHarmony - Digital Clarinet Community Platform
;; A blockchain-based platform for clarinet practice tracking, ensemble participation,
;; and musician community rewards

;; Contract constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))

;; Token constants
(define-constant token-name "ClarinetHarmony Melody Token")
(define-constant token-symbol "CMT")
(define-constant token-decimals u6)
(define-constant token-max-supply u42000000000) ;; 42k tokens with 6 decimals

;; Reward amounts (in micro-tokens)
(define-constant reward-practice u1800000) ;; 1.8 CMT
(define-constant reward-ensemble u4500000) ;; 4.5 CMT
(define-constant reward-achievement u12000000) ;; 12.0 CMT

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var next-ensemble-id uint u1)
(define-data-var next-session-id uint u1)

;; Token balances
(define-map token-balances principal uint)

;; Musician profiles
(define-map musician-profiles
  principal
  {
    artist-name: (string-ascii 20),
    skill-level: (string-ascii 10), ;; "beginner", "inter", "advanced", "master"
    sessions-played: uint,
    ensembles-led: uint,
    total-hours: uint,
    tone-quality: uint, ;; 1-5
    register-date: uint
  }
)

;; Clarinet ensembles
(define-map clarinet-ensembles
  uint
  {
    ensemble-name: (string-ascii 8),
    genre: (string-ascii 10), ;; "classical", "jazz", "folk", "modern"
    complexity: (string-ascii 6), ;; "simple", "medium", "expert"
    duration: uint, ;; minutes
    tempo-marking: uint, ;; BPM
    max-players: uint,
    conductor: principal,
    session-count: uint,
    harmony-score: uint ;; average harmony
  }
)

;; Practice sessions
(define-map practice-sessions
  uint
  {
    ensemble-id: uint,
    musician: principal,
    piece-practiced: (string-ascii 10),
    session-duration: uint, ;; minutes
    tempo-played: uint, ;; BPM
    articulation: uint, ;; 1-5
    intonation: uint, ;; 1-5
    breath-control: uint, ;; 1-5
    practice-memo: (string-ascii 15),
    session-date: uint,
    harmonious: bool
  }
)

;; Ensemble feedback
(define-map ensemble-feedback
  { ensemble-id: uint, reviewer: principal }
  {
    score: uint, ;; 1-10
    feedback-text: (string-ascii 15),
    conducting-style: (string-ascii 4), ;; "great", "good", "tough"
    feedback-date: uint,
    applause-count: uint
  }
)

;; Musician achievements
(define-map musician-achievements
  { musician: principal, achievement: (string-ascii 15) }
  {
    earned-date: uint,
    session-total: uint
  }
)

;; Helper function to get or create profile
(define-private (get-or-create-profile (musician principal))
  (match (map-get? musician-profiles musician)
    profile profile
    {
      artist-name: "",
      skill-level: "beginner",
      sessions-played: u0,
      ensembles-led: u0,
      total-hours: u0,
      tone-quality: u1,
      register-date: stacks-block-height
    }
  )
)

;; Token functions
(define-read-only (get-name)
  (ok token-name)
)

(define-read-only (get-symbol)
  (ok token-symbol)
)

(define-read-only (get-decimals)
  (ok token-decimals)
)

(define-read-only (get-balance (user principal))
  (ok (default-to u0 (map-get? token-balances user)))
)

(define-private (mint-tokens (recipient principal) (amount uint))
  (let (
    (current-balance (default-to u0 (map-get? token-balances recipient)))
    (new-balance (+ current-balance amount))
    (new-total-supply (+ (var-get total-supply) amount))
  )
    (asserts! (<= new-total-supply token-max-supply) err-invalid-input)
    (map-set token-balances recipient new-balance)
    (var-set total-supply new-total-supply)
    (ok amount)
  )
)

;; Create clarinet ensemble
(define-public (create-ensemble (ensemble-name (string-ascii 8)) (genre (string-ascii 10)) (complexity (string-ascii 6)) (duration uint) (tempo-marking uint) (max-players uint))
  (let (
    (ensemble-id (var-get next-ensemble-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len ensemble-name) u0) err-invalid-input)
    (asserts! (> duration u0) err-invalid-input)
    (asserts! (and (>= tempo-marking u40) (<= tempo-marking u200)) err-invalid-input)
    (asserts! (> max-players u0) err-invalid-input)
    
    (map-set clarinet-ensembles ensemble-id {
      ensemble-name: ensemble-name,
      genre: genre,
      complexity: complexity,
      duration: duration,
      tempo-marking: tempo-marking,
      max-players: max-players,
      conductor: tx-sender,
      session-count: u0,
      harmony-score: u0
    })
    
    ;; Update profile
    (map-set musician-profiles tx-sender
      (merge profile {ensembles-led: (+ (get ensembles-led profile) u1)})
    )
    
    ;; Award ensemble creation tokens
    (try! (mint-tokens tx-sender reward-ensemble))
    
    (var-set next-ensemble-id (+ ensemble-id u1))
    (print {action: "ensemble-created", ensemble-id: ensemble-id, conductor: tx-sender})
    (ok ensemble-id)
  )
)

;; Log practice session
(define-public (log-session (ensemble-id uint) (piece-practiced (string-ascii 10)) (session-duration uint) (tempo-played uint) (articulation uint) (intonation uint) (breath-control uint) (practice-memo (string-ascii 15)) (harmonious bool))
  (let (
    (session-id (var-get next-session-id))
    (ensemble (unwrap! (map-get? clarinet-ensembles ensemble-id) err-not-found))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> session-duration u0) err-invalid-input)
    (asserts! (and (>= tempo-played u30) (<= tempo-played u220)) err-invalid-input)
    (asserts! (and (>= articulation u1) (<= articulation u5)) err-invalid-input)
    (asserts! (and (>= intonation u1) (<= intonation u5)) err-invalid-input)
    (asserts! (and (>= breath-control u1) (<= breath-control u5)) err-invalid-input)
    
    (map-set practice-sessions session-id {
      ensemble-id: ensemble-id,
      musician: tx-sender,
      piece-practiced: piece-practiced,
      session-duration: session-duration,
      tempo-played: tempo-played,
      articulation: articulation,
      intonation: intonation,
      breath-control: breath-control,
      practice-memo: practice-memo,
      session-date: stacks-block-height,
      harmonious: harmonious
    })
    
    ;; Update ensemble stats if harmonious
    (if harmonious
      (let (
        (new-session-count (+ (get session-count ensemble) u1))
        (current-harmony (* (get harmony-score ensemble) (get session-count ensemble)))
        (harmony-value (/ (+ articulation intonation breath-control) u3))
        (new-harmony-score (/ (+ current-harmony harmony-value) new-session-count))
      )
        (map-set clarinet-ensembles ensemble-id
          (merge ensemble {
            session-count: new-session-count,
            harmony-score: new-harmony-score
          })
        )
        true
      )
      true
    )
    
    ;; Update profile
    (if harmonious
      (begin
        (map-set musician-profiles tx-sender
          (merge profile {
            sessions-played: (+ (get sessions-played profile) u1),
            total-hours: (+ (get total-hours profile) (/ session-duration u60)),
            tone-quality: (+ (get tone-quality profile) (/ intonation u15))
          })
        )
        (try! (mint-tokens tx-sender reward-practice))
        true
      )
      (begin
        (try! (mint-tokens tx-sender (/ reward-practice u4)))
        true
      )
    )
    
    (var-set next-session-id (+ session-id u1))
    (print {action: "session-logged", session-id: session-id, ensemble-id: ensemble-id})
    (ok session-id)
  )
)

;; Write ensemble feedback
(define-public (write-feedback (ensemble-id uint) (score uint) (feedback-text (string-ascii 15)) (conducting-style (string-ascii 4)))
  (let (
    (ensemble (unwrap! (map-get? clarinet-ensembles ensemble-id) err-not-found))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (and (>= score u1) (<= score u10)) err-invalid-input)
    (asserts! (> (len feedback-text) u0) err-invalid-input)
    (asserts! (is-none (map-get? ensemble-feedback {ensemble-id: ensemble-id, reviewer: tx-sender})) err-already-exists)
    
    (map-set ensemble-feedback {ensemble-id: ensemble-id, reviewer: tx-sender} {
      score: score,
      feedback-text: feedback-text,
      conducting-style: conducting-style,
      feedback-date: stacks-block-height,
      applause-count: u0
    })
    
    (print {action: "feedback-written", ensemble-id: ensemble-id, reviewer: tx-sender})
    (ok true)
  )
)

;; Give applause to feedback
(define-public (give-applause (ensemble-id uint) (reviewer principal))
  (let (
    (feedback (unwrap! (map-get? ensemble-feedback {ensemble-id: ensemble-id, reviewer: reviewer}) err-not-found))
  )
    (asserts! (not (is-eq tx-sender reviewer)) err-unauthorized)
    
    (map-set ensemble-feedback {ensemble-id: ensemble-id, reviewer: reviewer}
      (merge feedback {applause-count: (+ (get applause-count feedback) u1)})
    )
    
    (print {action: "feedback-applauded", ensemble-id: ensemble-id, reviewer: reviewer})
    (ok true)
  )
)

;; Update skill level
(define-public (update-skill-level (new-skill-level (string-ascii 10)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len new-skill-level) u0) err-invalid-input)
    
    (map-set musician-profiles tx-sender (merge profile {skill-level: new-skill-level}))
    
    (print {action: "skill-level-updated", musician: tx-sender, level: new-skill-level})
    (ok true)
  )
)

;; Claim achievement
(define-public (claim-achievement (achievement (string-ascii 15)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-none (map-get? musician-achievements {musician: tx-sender, achievement: achievement})) err-already-exists)
    
    ;; Check achievement requirements
    (let (
      (achievement-earned
        (if (is-eq achievement "session-master") (>= (get sessions-played profile) u100)
        (if (is-eq achievement "conductor-pro") (>= (get ensembles-led profile) u15)
        false)))
    )
      (asserts! achievement-earned err-unauthorized)
      
      ;; Record achievement
      (map-set musician-achievements {musician: tx-sender, achievement: achievement} {
        earned-date: stacks-block-height,
        session-total: (get sessions-played profile)
      })
      
      ;; Award achievement tokens
      (try! (mint-tokens tx-sender reward-achievement))
      
      (print {action: "achievement-claimed", musician: tx-sender, achievement: achievement})
      (ok true)
    )
  )
)

;; Update artist name
(define-public (update-artist-name (new-artist-name (string-ascii 20)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len new-artist-name) u0) err-invalid-input)
    (map-set musician-profiles tx-sender (merge profile {artist-name: new-artist-name}))
    (print {action: "artist-name-updated", musician: tx-sender})
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-musician-profile (musician principal))
  (map-get? musician-profiles musician)
)

(define-read-only (get-clarinet-ensemble (ensemble-id uint))
  (map-get? clarinet-ensembles ensemble-id)
)

(define-read-only (get-practice-session (session-id uint))
  (map-get? practice-sessions session-id)
)

(define-read-only (get-ensemble-feedback (ensemble-id uint) (reviewer principal))
  (map-get? ensemble-feedback {ensemble-id: ensemble-id, reviewer: reviewer})
)

(define-read-only (get-achievement (musician principal) (achievement (string-ascii 15)))
  (map-get? musician-achievements {musician: musician, achievement: achievement})
)