//
//  GameScene.swift
//  cpCST_iOS
//
//  Created by Daniel Garcia-Barnett on 9/18/25.
//

import SpriteKit
import CoreMotion
import UIKit

// MARK: - Config Struct
struct GameConfig: Codable {
    let lambda: CGFloat
    let lambdaIncRate: CGFloat
    let smoothing: CGFloat
}

class GameScene: SKScene {
    // MARK: - Modes
    var isCalibrating: Bool = true

    // MARK: - Circles
    let innerCircle = SKShapeNode(circleOfRadius: 10)
    let outerCircle = SKShapeNode(circleOfRadius: 20)
    var centerDot: SKShapeNode!

    // MARK: - Motion
    let motionManager = CMMotionManager()
    var lambda: CGFloat!
    var lambdaIncRate: CGFloat!
    var smoothing: CGFloat!
    var xAcceleration: CGFloat = 0.0
    var baseline: Double = 0.0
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

    // MARK: - Data Export
    var exportTimer: Timer?
    var exportData: [[String: Any]] = []

    // MARK: - Lifecycle
    override func didMove(to view: SKView) {
        backgroundColor = .black

        // Load config if exists
        if let config = loadConfig() {
            lambda = config.lambda
            lambdaIncRate = config.lambdaIncRate
            smoothing = config.smoothing
        } else {
            lambda = isCalibrating ? 10.0 : 1.0
            lambdaIncRate = 0.1
            smoothing = 0.75
        }

        setupCircles()
        setupUI()
        setupAccelerometer()
        startExporting()
    }

    // MARK: - Setup
    func setupCircles() {
        centerDot = SKShapeNode(circleOfRadius: 5)
        centerDot.fillColor = .red
        centerDot.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(centerDot)

        innerCircle.fillColor = .white
        innerCircle.alpha = 0.5
        innerCircle.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(innerCircle)

        outerCircle.fillColor = .white
        outerCircle.alpha = 0.5
        outerCircle.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(outerCircle)
    }

    func setupUI() {
        crashedLabel = SKLabelNode(text: "Crashed")
        crashedLabel.fontSize = 40
        crashedLabel.fontColor = .red
        crashedLabel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        crashedLabel.isHidden = true
        addChild(crashedLabel)

        lambdaLabel = SKLabelNode(text: String(format: "Lambda: %.2f", lambda))
        lambdaLabel.fontSize = 20
        lambdaLabel.fontColor = .white
        lambdaLabel.horizontalAlignmentMode = .right
        lambdaLabel.verticalAlignmentMode = .top
        lambdaLabel.position = CGPoint(x: size.width - 20, y: size.height - 20)
        addChild(lambdaLabel)

        scoreLabel = SKLabelNode(text: "Score: 0")
        scoreLabel.fontSize = 30
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .center
        scoreLabel.verticalAlignmentMode = .top
        scoreLabel.position = CGPoint(x: size.width / 2, y: size.height - 20)
        addChild(scoreLabel)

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

            if self.baseline == 0.0 { self.baseline = accel.acceleration.y }
            let delta = accel.acceleration.y - self.baseline
            self.xAcceleration = -CGFloat(delta) * (self.lambda ?? 10.0)
        }
    }

    func loadConfig() -> GameConfig? {
        let docURL = getDocumentsDirectory().appendingPathComponent("config.json")
        if let data = try? Data(contentsOf: docURL),
           let config = try? JSONDecoder().decode(GameConfig.self, from: data) {
            return config
        }

        guard let url = Bundle.main.url(forResource: "config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(GameConfig.self, from: data) else { return nil }

        return config
    }

    func getDocumentsDirectory() -> URL {
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - Data Export
    func startExporting() {
        exportTimer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { _ in
            self.logData()
        }
    }

    func logData() {
        let tilt = xAcceleration / max(lambda ?? 10.0, 0.001)
        let entry: [String: Any] = [
            "time": time,
            "lambda": lambda ?? 10.0,
            "circleX": innerCircle.position.x,
            "tilt": tilt
        ]
        exportData.append(entry)
    }

    func getDataDirectory() -> URL {
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dataDir = docsDir.appendingPathComponent("cpCST_Data")

        // Create folder if it doesn't exist
        if !FileManager.default.fileExists(atPath: dataDir.path) {
            do {
                try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true, attributes: nil)
                print("Created data folder at \(dataDir.path)")
            } catch {
                print("Failed to create data folder: \(error)")
            }
        }

        return dataDir
    }

    func saveExportData() {
        exportTimer?.invalidate()
        exportTimer = nil

        let dataDir = getDataDirectory()
        let filename = dataDir.appendingPathComponent("gameData.csv")

        var csvText = "time,lambda,circleX,tilt\n"
        for entry in exportData {
            let line = "\(entry["time"]!),\(entry["lambda"]!),\(entry["circleX"]!),\(entry["tilt"]!)\n"
            csvText.append(contentsOf: line)
        }

        do {
            try csvText.write(to: filename, atomically: true, encoding: .utf8)
            print("Saved data to \(filename)")
        } catch {
            print("Failed to save file: \(error)")
        }
    }

    // MARK: - Update Loop
    override func update(_ currentTime: TimeInterval) {
        var deltaTime: TimeInterval = 0
        if lastUpdateTime != 0 { deltaTime = currentTime - lastUpdateTime }
        lastUpdateTime = currentTime
        timeAccumulator += deltaTime

        // Smooth circle movement
        let targetX = innerCircle.position.x + xAcceleration
        innerCircle.position.x += (targetX - innerCircle.position.x) * (smoothing ?? 0.75)
        outerCircle.position.x = innerCircle.position.x

        // Increment lambda only if not crashing
        if isCalibrating && !isCrashing {
            lambda = (lambda ?? 10.0) + (lambdaIncRate ?? 0.1)
            lambdaLabel.text = String(format: "Lambda: %.2f", lambda ?? 10.0)
        }

        time += CGFloat(deltaTime)
        timeLabel.text = String(format: "Time: %.1f", time)

        while timeAccumulator >= 1.0 {
            timeAccumulator -= 1.0
            updateScore()
        }

        checkForCrash()
    }

    // MARK: - Score
    func updateScore() {
        let centerX = size.width / 2
        let distanceFromCenter = abs(innerCircle.position.x - centerX)
        if distanceFromCenter <= centerZoneRadius { score += 2 }
        else if distanceFromCenter <= outerZoneRadius { score += 1 }
        scoreLabel.text = "Score: \(Int(score))"
    }

    // MARK: - Crash
    func checkForCrash() {
        if isCrashing { return }

        if outerCircle.position.x - outerCircle.frame.width / 2 <= 0 ||
           outerCircle.position.x + outerCircle.frame.width / 2 >= size.width {

            isCrashing = true

            innerCircle.isHidden = true
            outerCircle.isHidden = true
            centerDot.isHidden = true
            lambdaLabel.isHidden = true
            crashedLabel.isHidden = false

            let wait = SKAction.wait(forDuration: 3)
            let reset = SKAction.run {
                let notification = UINotificationFeedbackGenerator()
                notification.notificationOccurred(.error)

                self.innerCircle.position = CGPoint(x: self.size.width/2, y: self.size.height/2)
                self.outerCircle.position = CGPoint(x: self.size.width/2, y: self.size.height/2)
                self.innerCircle.isHidden = false
                self.outerCircle.isHidden = false
                self.centerDot.isHidden = false
                self.crashedLabel.isHidden = true
                self.lambdaLabel.isHidden = false

                if self.isCalibrating {
                    self.lambda = (self.lambda ?? 10.0) / 2
                }

                self.crashCount += 1
                self.isCrashing = false
                
                if !self.isCalibrating || self.crashCount >= 10 {
                        self.saveExportData()
                    }

                if self.crashCount >= 10, let view = self.view {
                    let menuScene = MenuScene(size: self.size)
                    menuScene.scaleMode = .aspectFill
                    let transition = SKTransition.fade(withDuration: 0.5)
                    view.presentScene(menuScene, transition: transition)
                }
            }
            run(SKAction.sequence([wait, reset]))
        }
    }
}
