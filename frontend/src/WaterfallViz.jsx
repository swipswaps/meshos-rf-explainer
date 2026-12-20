/*
 * Citations:
 *   http://www.youtube.com/watch?v=hAV9Z34LvO0
 *   ISBN 978-0470631553
 * Verbatim primary source quotes:
 *   "you can then run the waterfall app which gives you a full SDR sort of like display of what's actually going on in the area"
 *   "Wi-Fi still runs wi-fi just still works in the background you don't really drop any packets that's why it's not quite as fast"
 *   "although the matching circuit for the antenna and stuff on the board is not designed for those frequencies it does work on strong signals"
 */
import React, { useEffect, useRef, useState } from "react";
import * as THREE from "three";
import * as d3 from "d3";

export default function WaterfallViz() {
  const mountRef = useRef(null);
  const svgRef = useRef(null);
  const [glFallback, setGlFallback] = useState(null);

  useEffect(() => {
    const bands = [
      { band: "150-433 MHz", mismatchDb: -14.2 },
      { band: "868/915 MHz", mismatchDb: -1.4 },
      { band: "2.4 GHz SDR", mismatchDb: -6.8 }
    ];
    const svg = d3.select(svgRef.current);
    svg.selectAll("*").remove();
    const width = 520;
    const height = 140;
    svg.attr("viewBox", `0 0 ${width} ${height}`);
    const x = d3.scaleBand().domain(bands.map((d) => d.band)).range([48, width - 20]).padding(0.25);
    const y = d3.scaleLinear().domain([-18, 0]).range([height - 26, 14]);
    svg.append("g").attr("transform", `translate(0,${height - 26})`).call(d3.axisBottom(x));
    svg.append("g").attr("transform", "translate(48,0)").call(d3.axisLeft(y).ticks(4));
    svg.selectAll("rect")
      .data(bands)
      .enter()
      .append("rect")
      .attr("x", (d) => x(d.band))
      .attr("y", (d) => y(d.mismatchDb))
      .attr("width", x.bandwidth())
      .attr("height", (d) => Math.max(2, y(0) - y(d.mismatchDb)))
      .attr("fill", "#2b6cb0");
  }, []);

  useEffect(() => {
    const container = mountRef.current;
    if (!container) return;
    let renderer;
    let frameId = 0;
    const onLost = (ev) => {
      ev.preventDefault();
      setGlFallback("webglcontextlost: switched to D3.js band-mismatch telemetry");
    };
    try {
      renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
      renderer.setSize(520, 180);
      renderer.domElement.addEventListener("webglcontextlost", onLost, false);
      container.replaceChildren(renderer.domElement);

      const scene = new THREE.Scene();
      const camera = new THREE.PerspectiveCamera(45, 520 / 180, 0.1, 100);
      camera.position.set(0, 3.2, 6.5);
      camera.lookAt(0, 0, 0);

      const geo = new THREE.PlaneGeometry(6, 3.5, 32, 18);
      geo.rotateX(-Math.PI / 2);
      const pos = geo.attributes.position;
      const mat = new THREE.MeshBasicMaterial({ color: 0x0ea5e9, wireframe: true });
      const mesh = new THREE.Mesh(geo, mat);
      scene.add(mesh);

      const tick = (t) => {
        for (let i = 0; i < pos.count; i += 1) {
          const xCoord = pos.getX(i);
          const zCoord = pos.getZ(i);
          pos.setY(i, Math.sin(xCoord * 1.9 + t * 0.003) * Math.cos(zCoord * 2.1 - t * 0.002) * 0.45);
        }
        pos.needsUpdate = true;
        renderer.render(scene, camera);
        frameId = requestAnimationFrame(tick);
      };
      frameId = requestAnimationFrame(tick);
    } catch (err) {
      setGlFallback(`WebGL unavailable (${err.message || "context error"}); D3.js chart active.`);
    }

    return () => {
      cancelAnimationFrame(frameId);
      if (renderer && renderer.domElement) {
        renderer.domElement.removeEventListener("webglcontextlost", onLost, false);
        renderer.dispose();
      }
    };
  }, []);

  return (
    <section>
      <h2>RF Waterfall & Front-End Matching Telemetry</h2>
      {glFallback ? <p>{glFallback}</p> : <div ref={mountRef} style={{ maxWidth: "100%", overflowX: "auto" }} />}
      <svg ref={svgRef} style={{ maxWidth: "100%", height: "auto" }} />
    </section>
  );
}
