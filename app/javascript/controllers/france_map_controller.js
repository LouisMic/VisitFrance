import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

const NO_DATA = { bg: "#E0E0E0", fg: "#1A1A1A" }

export default class extends Controller {
  static values = { progress: Object, colors: Array }

  async connect() {
    this.element.innerHTML = ""   // évite une carte en double au retour arrière (cache Turbo)
    this.map = L.map(this.element, { zoomSnap: 0.25, attributionControl: false })
    const geojson = await (await fetch("/departements.geojson")).json()
    this.layer = L.geoJSON(geojson, {
      style: (feature) => this.styleFor(feature),
      onEachFeature: (feature, layer) => this.setup(feature, layer)
    }).addTo(this.map)
    this.map.fitBounds(this.layer.getBounds())
  }

  disconnect() { this.map?.remove() }

  info(code) { return this.progressValue[code] || {} }

  colorFor(ratio) {
    if (ratio === null || ratio === undefined) return NO_DATA
    return this.colorsValue[Math.min(Math.floor((ratio * 100 + 1e-9) / 20), 4)]
  }

  styleFor(feature) {
    const { bg } = this.colorFor(this.info(feature.properties.code).ratio)
    return { fillColor: bg, fillOpacity: 1, color: "#FFFFFF", weight: 1.5 }
  }

  label(code, fg, extra = null) {
    if (!extra) return `<span style="color:${fg}">${code}</span>`
    return `<span style="background:#fff;color:#1A1A1A;padding:3px 8px;border-radius:9999px;box-shadow:0 1px 4px rgba(0,0,0,.25)">${code} · ${extra}</span>`
  }

  setup(feature, layer) {
    const code = feature.properties.code
    const { name, ratio } = this.info(code)
    const { fg } = this.colorFor(ratio)
    const pct = ratio == null ? "aucun lieu" : `${Math.round(ratio * 100)} %`

    layer.bindTooltip(this.label(code, fg), { permanent: true, direction: "center", className: "dept-label" })
    layer.on("mouseover", () => {
      layer.setStyle({ weight: 3, color: "#1A1A1A" })
      layer.setTooltipContent(this.label(code, fg, `${name} · ${pct}`))
    })
    layer.on("mouseout", () => {
      this.layer.resetStyle(layer)
      layer.setTooltipContent(this.label(code, fg))
    })
    layer.on("click", () => window.Turbo.visit(`/departments/${code}`))
  }
}
