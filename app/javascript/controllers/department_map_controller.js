import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

export default class extends Controller {
  static values = { markers: Array, styles: Object }

  connect() {
    this.element.innerHTML = ""
    this.map = L.map(this.element)
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 18, attribution: "© contributeurs OpenStreetMap"
    }).addTo(this.map)

    const markers = this.markersValue.map((m) => {
      const marker = L.circleMarker([m.lat, m.lng], this.styleFor(m.status))
      marker.bindTooltip(m.name)
      // La popup contient un turbo-frame qui charge la fiche du lieu depuis le serveur
      marker.bindPopup(`<turbo-frame id="place_popup" src="${m.url}">Chargement…</turbo-frame>`, { minWidth: 260, maxWidth: 320 })
      marker.on("popupopen", () => { this.activeMarker = marker })
      return marker.addTo(this.map)
    })

    if (markers.length > 0) {
      this.map.fitBounds(L.featureGroup(markers).getBounds(), { padding: [30, 30], maxZoom: 12 })
    } else {
      this.map.setView([46.6, 2.4], 6)
    }

    // Après chargement ou modification d'un statut : recolore le point et réajuste la popup
    this.onFrameLoad = (event) => {
      const status = event.target.querySelector("[data-place-status]")?.dataset.placeStatus
      if (status && this.activeMarker) this.activeMarker.setStyle(this.styleFor(status))
      this.activeMarker?.getPopup()?.update()
    }
    this.element.addEventListener("turbo:frame-load", this.onFrameLoad)
  }

  disconnect() {
    this.element.removeEventListener("turbo:frame-load", this.onFrameLoad)
    this.map?.remove()
  }

  styleFor(status) {
    const s = this.stylesValue[status] || this.stylesValue.a_faire
    return { radius: 8, weight: 2, color: s.border, fillColor: s.fill, fillOpacity: 1 }
  }
}
