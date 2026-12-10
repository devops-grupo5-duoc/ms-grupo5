## ¿Qué cambia?
<!-- Describe el cambio en 1-3 líneas. Un PR = un solo tema. -->

## ¿Por qué?
<!-- Motivo del cambio: funcionalidad, error, mejora de seguridad, etc. Enlaza el issue si existe (Closes #N). -->

## Tipo de cambio
- [ ] feat: nueva funcionalidad
- [ ] fix / hotfix: corrección de error
- [ ] ci: pipelines
- [ ] docs: documentación
- [ ] test: pruebas
- [ ] chore / refactor: mantenimiento

## ¿Cómo se probó?
<!-- Pruebas unitarias, docker compose up, endpoints probados, capturas, etc. -->

## Checklist antes de pedir revisión
- [ ] La rama sigue el formato `tipo/descripcion-corta` y apunta a la rama correcta (`develop`, o `main` solo desde `develop`/`hotfix/*`)
- [ ] Los commits siguen Conventional Commits (`tipo(alcance): descripción`)
- [ ] Los pipelines (CI, seguridad, cumplimiento) están en verde
- [ ] No se subieron contraseñas, tokens ni archivos `.env`
- [ ] Se actualizó el README si cambia el uso o la configuración
