import ARKit
import AVFoundation
import Flutter
import SceneKit
import UIKit

/// Nota 643: misura della scatola con ARKit (col LiDAR sugli iPhone Pro). Qui ci sono solo la
/// fotocamera e, a ogni fotogramma, cosa c'e' sotto il mirino al centro dello schermo (nota 658, come
/// l'app Misure): mirino, punti, testi e calcolo stanno in lib/widget/misura_scatola.dart e lib/servizi/misura.dart.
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
  private var ultimoInvio: TimeInterval = 0

  init(frame: CGRect, id: Int64, messaggero: FlutterBinaryMessenger) {
    vista = ARSCNView(frame: frame)
    canale = FlutterMethodChannel(name: "docsparcels/misura_vista_\(id)", binaryMessenger: messaggero)
    super.init()
    vista.delegate = self
    vista.isUserInteractionEnabled = false
    canale.setMethodCallHandler { [weak self] chiamata, esito in
      switch chiamata.method {
      case "pausa":
        self?.vista.session.pause()
        esito(nil)
      case "riprendi":
        self?.avvia()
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
    configurazione.planeDetection = [.horizontal]
    if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
      configurazione.sceneReconstruction = .mesh
    }
    vista.session.run(configurazione, options: [.resetTracking, .removeExistingAnchors])
  }

  /// Il piano orizzontale (tavolo, pavimento) sotto il mirino. Il piano gia' riconosciuto e' il piu' fermo,
  /// ma se il tavolo non e' ancora riconosciuto potrebbe essere il pavimento sotto: allora vale la stima piu' vicina.
  private func superficie(sotto centro: CGPoint, da occhio: SIMD3<Float>) -> SIMD3<Float>? {
    let piano = colpo(centro, .existingPlaneGeometry)
    let stima = colpo(centro, .estimatedPlane)
    guard let p = piano else { return stima }
    guard let s = stima else { return p }
    return simd_distance(occhio, s) < simd_distance(occhio, p) - 0.04 ? s : p
  }

  private func colpo(_ centro: CGPoint, _ bersaglio: ARRaycastQuery.Target) -> SIMD3<Float>? {
    guard let raggio = vista.raycastQuery(from: centro, allowing: bersaglio, alignment: .horizontal),
      let trovato = vista.session.raycast(raggio).first
    else { return nil }
    let t = trovato.worldTransform.columns.3
    return SIMD3<Float>(t.x, t.y, t.z)
  }

  // MARK: - ARSCNViewDelegate (thread del disegno)

  func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
    guard time - ultimoInvio > 0.03 else { return }
    ultimoInvio = time
    DispatchQueue.main.async { [weak self] in self?.manda() }
  }

  /// segue: la fotocamera sa dov'e'; occhio e verso: la linea di vista del mirino; superficie: il piano che
  /// incontra; matrice: dal mondo allo schermo (16 numeri per colonne), per disegnare i punti.
  private func manda() {
    let misura = vista.bounds.size
    guard misura.width > 0, misura.height > 0, let fotogramma = vista.session.currentFrame else { return }
    let centro = CGPoint(x: misura.width / 2, y: misura.height / 2)
    guard case .normal = fotogramma.camera.trackingState,
      let raggio = vista.raycastQuery(from: centro, allowing: .estimatedPlane, alignment: .any)
    else {
      canale.invokeMethod("fotogramma", arguments: ["segue": false])
      return
    }
    let verso = simd_normalize(raggio.direction)
    let posizione = vista.window?.windowScene?.interfaceOrientation ?? .portrait
    let m =
      fotogramma.camera.projectionMatrix(for: posizione, viewportSize: misura, zNear: 0.01, zFar: 50)
      * fotogramma.camera.viewMatrix(for: posizione)
    var matrice: [Double] = []
    for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] {
      matrice += [Double(c.x), Double(c.y), Double(c.z), Double(c.w)]
    }
    var dati: [String: Any] = [
      "segue": true, "matrice": matrice, "occhio": numeri(raggio.origin), "verso": numeri(verso),
    ]
    if let s = superficie(sotto: centro, da: raggio.origin) { dati["superficie"] = numeri(s) }
    canale.invokeMethod("fotogramma", arguments: dati)
  }

  private func numeri(_ v: SIMD3<Float>) -> [Double] {
    return [Double(v.x), Double(v.y), Double(v.z)]
  }

  func session(_ session: ARSession, didFailWithError error: Error) {
    let negata = (error as? ARError)?.code == .cameraUnauthorized
    DispatchQueue.main.async { [weak self] in
      self?.canale.invokeMethod("errore", arguments: negata ? "permesso" : "errore")
    }
  }
}
