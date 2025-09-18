//
//  GameScene.swift
//  cpCST_iOS
//
//  Created by Daniel Garcia-Barnett on 9/18/25.
//

import SpriteKit
import CoreMotion

class GameScene: SKScene {

    // MARK: - Modes
    var isCalibrating: Bool = true // true = calibration, false = continuous

    // MARK: - Circles
    let innerCircle = SKShapeNode(circleOfRadius: 10)
    let outerCircle = SKShapeNode(circleOfRadius: 20)
    var centerDot: SKShapeNode!

    // MARK: - Motion
    let motionManager = CMMotionManager()
    var xAcceleration: CGFloat = 0.0
    var baseline: Double = 0.0
    var lambda: CGFloat = 10.0          // Sensitivity
    var lambdaIncRate: CGFloat = 0.1   // Increment per frame in calibration
    var smoothing: CGFloat = 0.75      // 0 = no smoothing, 1 = very floaty
    var isCrashing: Bool = false

    // MARK: - Time & Score
    var time: CGFloat = 0
    var score: CGFloat = 0
    var lastUpdateTime: TimeInterval = 0
    var timeAccumulator: TimeInterval = 0
    var crashCount: Int = 0

    // MARK: - UI
    var crashedLabel: SKLabelNode!
    var lambdaLabel: SKLabelNode!
    var scoreLabel: SKLabelNode!
    var timeLabel: SKLabelNode!

    // MARK: - Scoring zones
    let centerZoneRadius: CGFloat = 10
    let outerZoneRadius: CGFloat = 20

    // MARK: - Lifecycle
    override func didMove(to view: SKView) {
        backgroundColor = .black

        // Initialize lambda based on mode
        lambda = isCalibrating ? 10.0 : 1.0

        setupCircles()
        setupUI()
        setupAccelerometer()
    }

    // MARK: - Setup
    func setupCircles() {
        // Center dot
        centerDot = SKShapeNode(circleOfRadius: 5)
        centerDot.fillColor = .red
        centerDot.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(centerDot)

        // Inner circle
        innerCircle.fillColor = .white
        innerCircle.alpha = 0.5
        innerCircle.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(innerCircle)

        // Outer circle
        outerCircle.fillColor = .white
        outerCircle.alpha = 0.5
        outerCircle.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(outerCircle)
    }

    func setupUI() {
        // Crashed label
        crashedLabel = SKLabelNode(text: "Crashed")
        crashedLabel.fontSize = 40
        crashedLabel.fontColor = .red
        crashedLabel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        crashedLabel.isHidden = true
        addChild(crashedLabel)

        // Lambda label (top-right)
        lambdaLabel = SKLabelNode(text: String(format: "Lambda: %.2f", lambda))
        lambdaLabel.fontSize = 20
        lambdaLabel.fontColor = .white
        lambdaLabel.horizontalAlignmentMode = .right
        lambdaLabel.verticalAlignmentMode = .top
        lambdaLabel.position = CGPoint(x: size.width - 20, y: size.height - 20)
        addChild(lambdaLabel)

        // Score label (top-center)
        scoreLabel = SKLabelNode(text: "Score: 0")
        scoreLabel.fontSize = 30
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .center
        scoreLabel.verticalAlignmentMode = .top
        scoreLabel.position = CGPoint(x: size.width / 2, y: size.height - 20)
        addChild(scoreLabel)

        // Time label (top-left)
        timeLabel = SKLabelNode(text: "Time: 0")
        timeLabel.fontSize = 20
        timeLabel.fontColor = .white
        timeLabel.horizontalAlignmentMode = .left
        timeLabel.verticalAlignmentMode = .top
        timeLabel.position = CGPoint(x: 20, y: size.height - 20)
        addChild(timeLabel)
    }

    func setupAccelerometer() {
        guard motionManager.isAccelerometerAvailable else { return }

        motionManager.accelerometerUpdateInterval = 0.02
        motionManager.startAccelerometerUpdates(to: OperationQueue.current!) { data, error in
            guard let accel = data else { return }

            if self.baseline == 0.0 {
                self.baseline = accel.acceleration.y
            }

            let delta = accel.acceleration.y - self.baseline
            self.xAcceleration = -CGFloat(delta) * self.lambda
        }
    }

    // MARK: - Update
    override func update(_ currentTime: TimeInterval) {
        // Delta time
        var deltaTime: TimeInterval = 0
        if lastUpdateTime != 0 {
            deltaTime = currentTime - lastUpdateTime
        }
        lastUpdateTime = currentTime
        timeAccumulator += deltaTime

        // Smooth circle movement
        let targetX = innerCircle.position.x + xAcceleration
        innerCircle.position.x += (targetX - innerCircle.position.x) * smoothing
        outerCircle.position.x = innerCircle.position.x

        // Increment lambda only if not crashing
        if isCalibrating && !isCrashing {
            lambda += lambdaIncRate
            lambdaLabel.text = String(format: "Lambda: %.2f", lambda)
        }

        // Update elapsed time
        time += CGFloat(deltaTime)
        timeLabel.text = String(format: "Time: %.1f", time)

        // Update score every second
        while timeAccumulator >= 1.0 {
            timeAccumulator -= 1.0
            updateScore()
        }

        // Check for edges (crash)
        checkForCrash()
    }

    // MARK: - Score
    func updateScore() {
        let centerX = size.width / 2
        let distanceFromCenter = abs(innerCircle.position.x - centerX)

        if distanceFromCenter <= centerZoneRadius {
            score += 2
        } else if distanceFromCenter <= outerZoneRadius {
            score += 1
        }

        scoreLabel.text = "Score: \(Int(score))"
    }

    // MARK: - Crash
    func checkForCrash() {
        if isCrashing { return }  // Skip if already handling a crash
        
        if outerCircle.position.x - outerCircle.frame.width / 2 <= 0 ||
           outerCircle.position.x + outerCircle.frame.width / 2 >= size.width {
            
            isCrashing = true  // Lock crash
            
            // Hide circles and UI
            innerCircle.isHidden = true
            outerCircle.isHidden = true
            centerDot.isHidden = true
            lambdaLabel.isHidden = true

            crashedLabel.isHidden = false

            // Reset after 3 seconds
            let wait = SKAction.wait(forDuration: 3)
            let reset = SKAction.run {
                // Haptic on crash
                let notification = UINotificationFeedbackGenerator()
                notification.notificationOccurred(.error)
                
                // Reset positions
                self.innerCircle.position = CGPoint(x: self.size.width / 2, y: self.size.height / 2)
                self.innerCircle.isHidden = false
                self.outerCircle.position = CGPoint(x: self.size.width / 2, y: self.size.height / 2)
                self.outerCircle.isHidden = false
                self.centerDot.isHidden = false
                self.crashedLabel.isHidden = true
                self.lambdaLabel.isHidden = false
                
                if self.isCalibrating {
                    self.lambda = self.lambda / 2
                }
                
                self.crashCount += 1
                self.isCrashing = false // Unlock crash after reset

                // Return to menu if 10 crashes
                if self.crashCount >= 10 {
                    if let view = self.view {
                        let menuScene = MenuScene(size: self.size)
                        menuScene.scaleMode = .aspectFill
                        let transition = SKTransition.fade(withDuration: 0.5)
                        view.presentScene(menuScene, transition: transition)
                    }
                }
            }
            run(SKAction.sequence([wait, reset]))
        }
    }
}
