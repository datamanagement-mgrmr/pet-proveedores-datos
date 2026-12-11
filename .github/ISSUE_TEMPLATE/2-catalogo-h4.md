---
name: "Catálogo (H4)"
about: "Agregar o corregir una especie, un indicador, un área o los parámetros de un indicador"
title: "H4: "
labels: ["catalogo-H4"]
---

<!-- El repositorio es público: no escribas datos de monitoreo, correos ni nombres de proveedores. -->

**Qué cambiar (hoja y fila):**

**Por qué / de dónde viene (plataforma, Herramienta 1, equipo):**

**Archivos**
- [ ] `descargas/H4_catalogo-vocabulario.xlsx`
- [ ] Ids sin espacios y escritos igual que en el vocabulario de la plataforma
- [ ] Si es un indicador: su fila en `indicator_species` (`codigo_corto`, `estadistico_anual`, `interpretacion`, `anios_linea_base`) y en la Referencia, parte 2
- [ ] ¿Hay que avisar a los ingenieros de la plataforma?
- [ ] Fecha de versión actualizada en cada archivo que cambió

**Publicar**
- [ ] Probar con Run App (que aparezca y se calcule bien)
- [ ] Source de `mantenimiento/actualizar_app.R`
- [ ] `render`
- [ ] Commit (con `Closes #número`) y Push
- [ ] Revisado en el sitio (incógnito)
