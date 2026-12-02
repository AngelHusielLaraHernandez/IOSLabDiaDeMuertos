import datetime, json, urllib.error, urllib.request

project = "demo-hanal-social"
base = f"http://127.0.0.1:8080/v1/projects/{project}/databases/(default)/documents/"
auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:"
def request(url, method="GET", body=None, token=None, status=200):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    data = json.dumps(body).encode() if body is not None else None
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data, headers, method=method)) as response:
            assert response.status == status, (url, response.status, status)
            return json.load(response)
    except urllib.error.HTTPError as e:
        assert e.code == status, (url, e.code, status, e.read().decode())

def account(name):
    return request(auth + "signUp?key=demo", "POST",
                   {"email": f"{name}@example.test", "password": "test-pass-123", "returnSecureToken": True})

def doc(**fields):
    return {"fields": {key: {"stringValue": value} for key, value in fields.items()}}

def stamped(**fields):
    data = doc(**fields)
    data["fields"]["creada"] = {"timestampValue": datetime.datetime.now(datetime.timezone.utc).isoformat()}
    return data

ana, victor, externo = [account(name) for name in ("ana", "victor", "externo")]
for perfil, alias in [(ana, "Ana"), (victor, "Victor")]:
    request(base + "miembros/" + perfil["localId"], "PATCH", doc(alias=alias), "owner")

ta, tv, te = [perfil["idToken"] for perfil in (ana, victor, externo)]
post_id = "eea808ed-4b04-45a2-ae4f-f6cfa7ae348b"
post = base + "publicaciones/" + post_id
request(base + "publicaciones", status=403)
request(base + "publicaciones", token=te, status=403)
request(base + "miembros/" + externo["localId"], "PATCH", doc(alias="Externo"), te, status=403)
request(post, "PATCH", stamped(propietario=ana["localId"], autor="Victor", titulo="Altar", recuerdo="",
                                 modelo="Ofrenda-v1", elementos='{"ocultos":["retrato"]}'), ta, 403)
request(post, "PATCH", stamped(propietario=ana["localId"], autor="Ana", titulo="Altar", recuerdo="",
                                 modelo="Ofrenda-v1", elementos='{"ocultos":["retrato"]}'), ta)
assert request(base + "publicaciones?pageSize=10&orderBy=creada%20desc", token=tv)["documents"]
request(post, "DELETE", token=tv, status=403)
marca = base + "miembros/" + victor["localId"] + "/marcas/like_" + post_id
request(marca, "PATCH", doc(tipo="like", publicacion=post_id), tv)
request(marca, token=ta, status=403)
request(marca, "DELETE", token=ta, status=403)
request(marca, "DELETE", token=tv)
guardada = base + "miembros/" + victor["localId"] + "/marcas/guardada_" + post_id
request(guardada, "PATCH", doc(tipo="guardada", publicacion=post_id), tv)
request(guardada, token=tv)
request(guardada, token=ta, status=403)
request(guardada, "DELETE", token=tv)
comentario = post + "/comentarios/1"
request(comentario, "PATCH", stamped(propietario=victor["localId"], autor="Victor", texto="Gracias por compartir."), tv)
assert request(comentario, token=ta)["fields"]["texto"]["stringValue"]
request(comentario, "DELETE", token=ta, status=403)
request(base + "miembros/" + victor["localId"], "DELETE", token="owner")
request(post, token=tv, status=403)
request(comentario, token=tv, status=403)
request(base + "miembros/" + victor["localId"], "PATCH", doc(alias="Victor"), "owner")
request(post, "DELETE", token=ta)
request(post, token=tv, status=404)
request(comentario, token=tv, status=403)
request(post + "/comentarios/2", "PATCH", stamped(propietario=victor["localId"], autor="Victor", texto="Tarde"), tv, 403)
# Nuevos controles de publicación en la beta privada.
import base64
import uuid
def nuevo_id():
    return str(uuid.uuid4())

def conteo(ruta, token):
    filas = request(ruta + ":runAggregationQuery", "POST",
                    {"structuredAggregationQuery": {"structuredQuery": {"from": [{"collectionId": "likes"}]},
                                                       "aggregations": [{"alias": "total", "count": {}}]}},
                    token)
    return next(int(fila["result"]["aggregateFields"]["total"]["integerValue"]) for fila in filas if "result" in fila)

id_retrato = nuevo_id()
destino = base + "publicaciones/" + id_retrato
retrato = stamped(propietario=ana["localId"], autor="Ana", titulo="Altar compartido", recuerdo="",
                  modelo="Ofrenda-v1", elementos='{"ocultos":[]}')
retrato["fields"]["retratoIzquierdo"] = {"bytesValue": base64.b64encode(b"beta").decode()}
retrato["fields"]["retratoDerecho"] = {"bytesValue": base64.b64encode(b"b" * 100001).decode()}
request(destino, "PATCH", retrato, ta, 403)
del retrato["fields"]["retratoDerecho"]
request(destino, "PATCH", retrato, ta)
campos = request(destino, token=tv)["fields"]
assert base64.b64decode(campos["retratoIzquierdo"]["bytesValue"]) == b"beta"
assert "retratoDerecho" not in campos
proyeccion = request(base + "publicaciones?mask.fieldPaths=titulo&mask.fieldPaths=autor", token=tv)
assert all("retratoIzquierdo" not in fila["fields"] for fila in proyeccion["documents"])
request(destino, token=te, status=403)
portada = {"fields": {"portadaAltar": {"bytesValue": base64.b64encode(b"muestra").decode()}}}
actualizar_portada = destino + "?updateMask.fieldPaths=portadaAltar"
request(actualizar_portada, "PATCH", portada, tv, status=403)
request(actualizar_portada, "PATCH", doc(portadaAltar="no es imagen"), ta, status=403)
request(actualizar_portada, "PATCH", portada, ta)
request(actualizar_portada, "PATCH", portada, ta, status=403)
assert request(destino + "?mask.fieldPaths=portadaAltar", token=tv)["fields"] == portada["fields"]
assert request(destino, token=tv)["fields"]["retratoIzquierdo"] == campos["retratoIzquierdo"]
con_portada = stamped(propietario=ana["localId"], autor="Ana", titulo="Altar con portada", recuerdo="",
                      modelo="Ofrenda-v1", elementos='{"ocultos":["retrato"]}')
con_portada["fields"]["portadaAltar"] = {"bytesValue": base64.b64encode(b"x" * 100001).decode()}
otra_publicacion = base + "publicaciones/" + nuevo_id()
request(otra_publicacion, "PATCH", con_portada, ta, status=403)
con_portada["fields"].update(portada["fields"])
request(otra_publicacion, "PATCH", con_portada, ta)

like = destino + "/likes/" + victor["localId"]
assert conteo(destino, tv) == 0
request(like, "PATCH", doc(tipo="like"), ta, 403)
request(like, "PATCH", doc(tipo="like"), tv)
request(like, "PATCH", doc(tipo="like"), tv)
assert conteo(destino, ta) == 1
request(like, "DELETE", token=ta, status=403)
request(like, "DELETE", token=tv)
assert conteo(destino, ta) == 0

id_comentario = nuevo_id()
comentario2 = destino + "/comentarios/" + id_comentario
request(comentario2, "PATCH", stamped(propietario=victor["localId"], autor="Victor", texto="Texto de prueba"), tv)
id_reporte = nuevo_id()
reporte = base + "reportes/" + id_reporte
reporte_valido = stamped(reportante=ana["localId"], publicacion=id_retrato,
                         comentario=id_comentario, motivo="Datos personales")
request(reporte, "PATCH", reporte_valido, te, 403)
request(reporte, "PATCH", reporte_valido, ta)
request(reporte, token=ta, status=403)
request(reporte, token=tv, status=403)
request(comentario2, "DELETE", token=ta, status=403)
request(comentario2, "DELETE", token=tv)
request(comentario2, token=ta, status=404)
request(base + "miembros/" + ana["localId"], "PATCH", doc(alias="Ana", rol="moderador"), "owner")
request(reporte, token=ta)
request(reporte, "DELETE", token=ta)
reporte_publicacion = base + "reportes/" + nuevo_id()
request(reporte_publicacion, "PATCH", stamped(reportante=ana["localId"], publicacion=id_retrato,
        comentario="", motivo="Otro"), ta)
request(base + "reportes", token=ta)
request(destino, "DELETE", token=ta)
request(reporte_publicacion, "DELETE", token=ta)
moderado = base + "publicaciones/" + nuevo_id()
request(moderado, "PATCH", stamped(propietario=victor["localId"], autor="Victor", titulo="Revisión",
        recuerdo="", modelo="Ofrenda-v1", elementos='{"ocultos":["retrato"]}'), tv)
request(moderado, "DELETE", token=ta)
request(moderado, token=tv, status=404)
print("FIREBASE_SOCIAL_OK: acceso, retratos selectivos, conteo único, comentarios propios y moderación")

# Una ofrenda por enlace admite lecturas directas de miembros y solo aparece en el listado de su autor.
privada_id = nuevo_id()
privada = base + "ofrendasPorEnlace/" + privada_id
datos_privados = stamped(propietario=ana["localId"], autor="Ana", titulo="Solo con enlace", recuerdo="",
                         modelo="Ofrenda-v1", elementos='{"ocultos":["retrato"]}')
datos_privados["fields"].update(portada["fields"])
request(privada, "PATCH", datos_privados, tv, status=403)
request(privada, "PATCH", datos_privados, ta)
assert request(privada, token=tv)["fields"]["titulo"]["stringValue"] == "Solo con enlace"
request(privada, status=403)
request(privada, token=te, status=403)
request(base + "ofrendasPorEnlace", token=tv, status=403)
request(base + "ofrendasPorEnlace", token=ta, status=403)
request(base + "publicaciones/" + privada_id, token=tv, status=404)

def consulta_enlaces(propietario, token, status=200):
    return request(base.rstrip("/") + ":runQuery", "POST", {
        "structuredQuery": {
            "from": [{"collectionId": "ofrendasPorEnlace"}],
            "where": {"fieldFilter": {"field": {"fieldPath": "propietario"}, "op": "EQUAL",
                                      "value": {"stringValue": propietario}}}
        }
    }, token, status)

consulta_enlaces(ana["localId"], tv, status=403)
assert consulta_enlaces(ana["localId"], ta)[0]["document"]["name"].endswith(privada_id)
assert not any("document" in fila for fila in consulta_enlaces(victor["localId"], tv))
request(privada, "DELETE", token=tv, status=403)
request(privada, "DELETE", token=ta)
request(privada, token=tv, status=404)
print("FIREBASE_VISIBILIDAD_OK: lectura por enlace, listado propio y revocación")
