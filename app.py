import os
from flask import Flask, request, jsonify, send_file
from fpdf import FPDF
import io

# Importamos todas las funciones de tu archivo procedures.py
import db
from procedures import (
    crear_usuario, login_user, logout, actualizar_perfil, 
    gestionar_usuarios, crear_evento, editar_evento, 
    eliminar_evento, obtener_datos_grafica_boletos_cantidad, obtener_detalles_evento, 
    generar_reporte_ventas, enviar_notificacion,supervisar_eventos,
    administrar_boletos,consultar_ventas,validar_qr,generar_reporte_pagos,actualizar_estado,
    generar_boletos,marcar_usado, ver_todas_las_ordenes, ver_todos_los_pagos,
    obtener_boletos_validos_por_evento, obtener_precio_boletos_eventos
)

app = Flask(__name__)


@app.after_request
def add_cors_headers(response):
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    return response


@app.route("/", defaults={"path": ""}, methods=["OPTIONS"])
@app.route("/<path:path>", methods=["OPTIONS"])
def handle_options(path):
    return ("", 204)


# --- RUTAS DE USUARIOS ---

@app.route("/api/usuarios", methods=["POST"])
def api_crear_usuario():
    data = request.json
    nombre = data.get("nombre")
    correo = data.get("correo")  # Ahora coincide con el JS
    password = data.get("password")
    tipo = data.get("tipo")      # Ahora coincide con el JS

    if not all([nombre, correo, password, tipo]):
        return jsonify({"success": False, "error": "Faltan datos obligatorios"}), 400

    res = crear_usuario(nombre, correo, password, tipo)
    return jsonify(res)


@app.route("/api/login", methods=["POST"])
def api_login():
    data = request.json
    
    result = login_user(data.get("email"), data.get("password"))

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 401


@app.route("/api/logout", methods=["POST"])
def api_logout():
    data = request.json
    
    result = logout(data.get("user_id"))

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 400
@app.route("/api/actualizar-perfil", methods=["POST"])
def api_actualizar_perfil():
    data = request.json
    
    result = actualizar_perfil(
        data.get("user_id"),
        data.get("nombre"),
        data.get("email"),
        data.get("password")
    )

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 400

@app.route("/api/usuarios", methods=["GET"])
def api_gestionar_usuarios():
    # Como es un GET para listar, no lleva cuerpo JSON
    result = gestionar_usuarios()

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 500


# --- RUTAS DE EVENTOS ---

@app.route("/api/crear-evento", methods=["POST"])
def api_crear_evento():
    data = request.json
    
    result = crear_evento(
        data.get("titulo"),
        data.get("fecha"),
        data.get("ubicacion"),
        data.get("capacidad"),
        data.get("descripcion"),
        data.get("categoria", "") or "",
        data.get("org_id"),
        data.get("url")
    )

    if result["success"]:
        return jsonify(result), 201
    else:
        return jsonify(result), 400
@app.route("/api/editar-evento", methods=["POST"])
def api_editar_evento():
    data = request.json
    
    result = editar_evento(
        data.get("evento_id"),
        data.get("titulo"),
        data.get("fecha"),
        data.get("ubicacion"),
        data.get("capacidad"),
        data.get("descripcion"),
        data.get("categoria", "") or "",
        data.get("url")
    )

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 400

@app.route("/api/eliminar-evento", methods=["POST"])
def api_eliminar_evento():
    data = request.json
    
    result = eliminar_evento(data.get("evento_id"))

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 400

@app.route("/api/evento/<int:evento_id>", methods=["GET"])
def api_obtener_detalles_evento(evento_id):
    # El ID del evento viene directamente en la URL /api/evento/5
    result = obtener_detalles_evento(evento_id)

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 404


# --- RUTAS DE REPORTES Y NOTIFICACIONES ---

@app.route("/api/enviar-notificacion", methods=["POST"])
def api_enviar_notificacion():
    data = request.json
    
    result = enviar_notificacion(
        data.get("usuario_id"),
        data.get("mensaje")
    )

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 400

@app.route("/api/supervisar-eventos", methods=["POST"])
def api_supervisar_eventos():
    result = supervisar_eventos()
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400

@app.route("/api/administrar-boletos", methods=["POST"])
def api_administrar_boletos():
    data = request.json
    evento_id = data.get("evento_id")
    
    result = administrar_boletos(evento_id)
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400

@app.route("/api/consultar-ventas", methods=["POST"])
def api_consultar_ventas():
    data = request.json
    organizador_id = data.get("organizador_id")
    
    result = consultar_ventas(organizador_id)
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400

@app.route("/api/validar-qr", methods=["POST"])
def api_validar_qr():
    data = request.json
    codigo_qr = data.get("codigo_qr")
    
    result = validar_qr(codigo_qr)
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400

@app.route("/api/actualizar-estado", methods=["POST"])
def api_actualizar_estado():
    data = request.json
    evento_id = data.get("evento_id")
    nuevo_estado = data.get("nuevo_estado")
    
    result = actualizar_estado(evento_id, nuevo_estado)
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400

@app.route("/api/marcar-usado", methods=["POST"])
def api_marcar_usado():
    data = request.json
    boleto_id = data.get("boleto_id")
    
    result = marcar_usado(boleto_id)
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 400



@app.route("/api/generar-boletos", methods=["POST"])
def api_generar_boletos():
    data = request.get_json()
    
    if not data:
        return jsonify({"success": False, "error": "No se recibieron datos"}), 400
        
    evento_id = data.get("evento_id")
    precio = data.get("precio")
    
    resultado = generar_boletos(evento_id, precio)
    return jsonify(resultado)

@app.route("/api/reportes/imprimir", methods=["POST"])
def api_imprimir_reportes():
    data = request.json
    if not data:
        return jsonify({"success": False, "error": "No se recibieron datos"}), 400
        
    tipo = data.get("tipo")

    try:
        if tipo == "ventas":
            res = generar_reporte_ventas()
            titulo_doc = "REPORTE DE VENTAS TOTALES"
        elif tipo == "pagos":
            res = generar_reporte_pagos()
            titulo_doc = "REPORTE DE PAGOS COMPLETADOS"
        else:
            return jsonify({"success": False, "error": "Tipo no válido"}), 400

        if not res["success"]:
            return jsonify(res), 500

        datos = res.get("data", [])

        # PDF
        pdf = FPDF()
        pdf.add_page()

        # ====== LOGO ======
        try:
            pdf.image("Logo peje tickets.png", x=85, y=8, w=40)
        except:
            pass  # si no encuentra el logo no rompe el reporte

        pdf.ln(25)

        # ====== TÍTULO ======
        pdf.set_font("Arial", 'B', 16)
        pdf.cell(190, 10, txt="PEJE TICKETS", ln=True, align='C')

        pdf.set_font("Arial", 'B', 12)
        pdf.cell(190, 8, txt=titulo_doc, ln=True, align='C')

        pdf.ln(5)
        pdf.set_draw_color(0, 0, 0)
        pdf.line(10, pdf.get_y(), 200, pdf.get_y())
        pdf.ln(5)

        # ====== CONTENIDO ======
        for fila in datos:
            pdf.set_font("Arial", size=10)
            linea = " | ".join([f"{str(k).upper()}: {v}" for k, v in fila.items()])
            
            pdf.set_fill_color(240, 240, 240)
            pdf.multi_cell(190, 8, txt=linea, border=1, fill=True)
            pdf.ln(1)

        # ====== OUTPUT ======
        output = io.BytesIO()
        pdf.output(output)
        output.seek(0)

        return send_file(
            output, 
            mimetype="application/pdf",
            download_name=f"reporte_{tipo}.pdf",
            as_attachment=False
        )

    except Exception as e:
        return jsonify({"success": False, "error": str(e)}), 500

@app.route("/api/pagos", methods=["POST"])
def api_ver_todos_los_pagos():
    result = ver_todos_los_pagos()
    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 500
    
@app.route("/api/ordenes", methods=["POST"])
def api_ver_todas_las_ordenes():
    result = ver_todas_las_ordenes()
    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 500



@app.route("/api/grafica-boletos", methods=["GET"])
def api_grafica_boletos():
    result = obtener_datos_grafica_boletos_cantidad()

    if result["success"]:
        return jsonify(result), 200
    else:
        return jsonify(result), 500


@app.route("/api/boletos-validos-por-evento", methods=["GET", "POST"])
def api_boletos_validos_por_evento():
    """Lectura: conteo por evento de boletos vendidos con asiento válido (SP)."""
    result = obtener_boletos_validos_por_evento()
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 500


@app.route("/api/precio-boletos-eventos", methods=["GET", "POST"])
def api_precio_boletos_eventos():
    """Lectura: precio oficial por evento (SP obtenerPrecioBoletosEventos)."""
    result = obtener_precio_boletos_eventos()
    if result["success"]:
        return jsonify(result), 200
    return jsonify(result), 500


if __name__ == "__main__":
    app.run(debug=True)
