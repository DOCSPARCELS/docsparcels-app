import ARKit
import AVFoundation
import Flutter
import SceneKit
import UIKit

/// Nota 643: misura della scatola con ARKit (col LiDAR sugli iPhone Pro). Qui ci sono solo la
/// fotocamera, il punto del mondo sotto il dito e dove i punti toccati si vedono a ogni fotogramma:
/// disegno, testi e calcolo delle misure stanno in lib/widget/misura_scatola.dart e lib/servizi/misura.dart.
enum MisuraScatola {
  static func registra(_ registro: FlutterPluginRegistrar) {
    let canale = FlutterMethodChannel(name: "docsparcels/misura", binaryMessenger: registro.messenger())
    canale.setMethodCallHandler { chiamata, esito in
      switch chiamata.method {
      case "stato":
        esito([
          "disponibile": ARWorldTrackingConfiguration.isSupported,
          "lidar": ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh),
        ])
      case "prepara":
        AVCaptureDevice.requestAccess(for: .video) { permesso in
          DispatchQueue.main.async { esito(permesso ? "ok" : "permesso") }
        }
      default:
        esito(FlutterMethodNotImplemented)
      }
    }
    registro.register(FabbricaMisura(messaggero: registro.messenger()), withId: "docsparcels/misura_vista")
  }
}

final class FabbricaMisura: NSObject, FlutterPlatformViewFactory {
  private let messaggero: FlutterBinaryMessenger

  init(messaggero: FlutterBinaryMessenger) {
    self.messaggero = messaggero
    super.init()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    return VistaMisura(frame: frame, id: viewId, messaggero: messaggero)
  }
}

final class VistaMisura: NSObject, FlutterPlatformView, ARSCNViewDelegate {
  private let vista: ARSCNView
  private let canale: FlutterMethodChannel
  private var punti: [SCNVector3] = []
  private var ultimoInvio: TimeInterval = 0

  init(frame: CGRect, id: Int64, messaggero: FlutterBinaryMessenger) {
    vista = ARSCNView(frame: frame)
    canale = FlutterMethodChannel(name: "docsparcels/misura_vista_\(id)", binaryMessenger: messaggero)
    super.init()
    vista.delegate = self
    vista.isUserInteractionEnabled = false
    canale.setMethodCallHandler { [weak self] chiamata, esito in
      guard let self = self else {
        esito(nil)
        return
      }
      switch chiamata.method {
      case "tocca":
        let dati = chiamata.arguments as? [String: Any]
        let x = (dati?["x"] as? NSNumber)?.doubleValue ?? 0
        let y = (dati?["y"] as? NSNumber)?.doubleValue ?? 0
        guard self.punti.count < 4, let punto = self.punto(sotto: CGPoint(x: x, y: y)) else {
          esito(false)
          return
        }
        self.punti.append(punto)
        esito(true)
      case "azzera":
        self.punti = []
        esito(nil)
      case "pausa":
        self.vista.session.pause()
        esito(nil)
      case "riprendi":
        self.avvia()
        esito(nil)
      default:
        esito(FlutterMethodNotImplemented)
      }
    }
    avvia()
  }

  deinit {
    canale.setMethodCallHandler(nil)
    vista.session.pause()
  }

  func view() -> UIView {
    return vista
  }

  private func avvia() {
    let configurazione = ARWorldTrackingConfiguration()
    configurazione.planeDetection = [.horizontal, .vertical]
    if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
      configurazione.sceneReconstruction = .mesh
    }
    punti = []
    vista.session.run(configurazione, options: [.resetTracking, .removeExistingAnchors])
  }

  /// Il punto del mondo sotto il dito. Sull'angolo di una scatola basta un capello e si prende lo sfondo
  /// dietro: si guarda anche tutto intorno e vale la superficie piu' vicina alla fotocamera.
  private func punto(sotto p: CGPoint) -> SCNVector3? {
    guard let raggio = vista.raycastQuery(from: p, allowing: .estimatedPlane, alignment: .any) else { return nil }
    let occhio = raggio.origin
    var vicino: Float?
    for (dx, dy) in [(0, 0), (-7, 0), (7, 0), (0, -7), (0, 7), (-5, -5), (5, -5), (-5, 5), (5, 5)] as [(CGFloat, CGFloat)] {
      let q = CGPoint(x: p.x + dx, y: p.y + dy)
      guard let query = vista.raycastQuery(from: q, allowing: .estimatedPlane, alignment: .any),
        let trovato = vista.session.raycast(query).first
      else { continue }
      let t = trovato.worldTransform.columns.3
      let lontano = simd_distance(occhio, SIMD3<Float>(t.x, t.y, t.z))
      if vicino == nil || lontano < vicino! { vicino = lontano }
    }
    guard let distanza = vicino, distanza > 0.05, distanza < 8 else { return nil }
    let w = occhio + simd_normalize(raggio.direction) * distanza
    return SCNVector3(w.x, w.y, w.z)
  }

  // MARK: - ARSCNViewDelegate (thread del disegno)

  func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
    guard time - ultimoInvio > 0.03 else { return }
    ultimoInvio = time
    DispatchQueue.main.async { [weak self] in self?.manda() }
  }

  private func manda() {
    var mondo: [Double] = []
    var schermo: [Double] = []
    for p in punti {
      let s = vista.projectPoint(p)
      mondo += [Double(p.x), Double(p.y), Double(p.z)]
      schermo += [Double(s.x), Double(s.y), s.z < 1 ? 1 : 0]
    }
    var segue = false
    if let fotogramma = vista.session.currentFrame, case .normal = fotogramma.camera.trackingState {
      segue = true
    }
    canale.invokeMethod("punti", arguments: ["segue": segue, "mondo": mondo, "schermo": schermo])
  }

  func session(_ session: ARSession, didFailWithError error: Error) {
    let negata = (error as? ARError)?.code == .cameraUnauthorized
    DispatchQueue.main.async { [weak self] in
      self?.canale.invokeMethod("errore", arguments: negata ? "permesso" : "errore")
    }
  }
}
