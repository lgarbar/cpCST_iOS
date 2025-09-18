//
//  MenuScene.swift
//  cpCST_iOS
//
//  Created by Daniel Garcia-Barnett on 9/18/25.
//

import SpriteKit

class MenuScene: SKScene {

    override func didMove(to view: SKView) {
        backgroundColor = .black

        // Title
        let titleLabel = SKLabelNode(text: "cpCST")
        titleLabel.fontSize = 40
        titleLabel.fontColor = .white
        titleLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.75)
        addChild(titleLabel)

        // Create buttons
        createButton(text: "Phase 1", position: CGPoint(x: size.width / 2, y: size.height * 0.5), color: .green, name: "phase1")
        createButton(text: "Phase 2", position: CGPoint(x: size.width / 2, y: size.height * 0.35), color: .blue, name: "phase2")
    }

    func createButton(text: String, position: CGPoint, color: UIColor, name: String) {
        // Button background
        let button = SKShapeNode(rectOf: CGSize(width: 200, height: 60), cornerRadius: 10)
        button.fillColor = color
        button.strokeColor = .white
        button.lineWidth = 2
        button.position = position
        button.name = name
        addChild(button)

        // Button label
        let label = SKLabelNode(text: text)
        label.fontSize = 24
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.position = CGPoint.zero
        label.fontName = "Helvetica-Bold"  // <- bold font
        label.name = name // important so taps hit label as well
        button.addChild(label)
    }

    // Handle taps
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let notification = UINotificationFeedbackGenerator()
        notification.notificationOccurred(.error)
        let location = touch.location(in: self)
        let nodesAtPoint = nodes(at: location)

        for node in nodesAtPoint {
            guard let nodeName = node.name, (nodeName == "phase1" || nodeName == "phase2") else { continue }

            // Button effect: fade + scale
            let scaleDown = SKAction.scale(to: 0.9, duration: 0.05)
            let scaleUp = SKAction.scale(to: 1.0, duration: 0.05)
            let fade = SKAction.fadeAlpha(to: 0.5, duration: 0.05)
            let fadeBack = SKAction.fadeAlpha(to: 1.0, duration: 0.05)
            let buttonEffect = SKAction.group([SKAction.sequence([scaleDown, scaleUp]), SKAction.sequence([fade, fadeBack])])
            node.run(buttonEffect)

            // Transition to GameScene after short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                let gameScene = GameScene(size: self.size)
                gameScene.scaleMode = .aspectFill
                gameScene.isCalibrating = (nodeName == "phase1")
                let transition = SKTransition.fade(withDuration: 0.5)
                self.view?.presentScene(gameScene, transition: transition)
            }
            break
        }
    }
}
