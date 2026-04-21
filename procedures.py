from db import get_connection

def crear_usuario(nombre, email, password, tipo):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)

    try:
        # Llamamos al procedimiento para crear usuario
        cursor.callproc("crearUsuario", [nombre, email, password, tipo])

        data = []
        # Capturamos el SELECT con el ID que retorna el SP
        for result in cursor.stored_results():
            data = result.fetchall()

        # ⚠️ IMPORTANTE: El SP hace INSERTs, por lo que el commit es obligatorio
        conexion.commit()

        if data:
            return {
                "success": True,
                "id": data[0]["id"]
            }
        else:
            return {
                "success": False,
                "error": "No se pudo obtener el ID del usuario creado"
            }

    except Exception as e:
        conexion.rollback()
        return {
            "success": False,
            "error": str(e)
        }

    finally:
        cursor.close()
        conexion.close()


def login_user(email, password):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)

    try:
        # Llamamos al procedimiento de login
        cursor.callproc("login", [email, password])

        user = []
        # Capturamos los datos del usuario que retorna el SP
        for result in cursor.stored_results():
            user = result.fetchall()

        # ⚠️ IMPORTANTE: aunque sea SELECT, tu SP hace UPDATE
        conexion.commit()

        if user:
            return {
                "success": True,
                "user": user[0]  # solo un usuario
            }
        else:
            return {
                "success": False,
                "error": "Credenciales incorrectas"
            }

    except Exception as e:
        conexion.rollback()
        return {
            "success": False,
            "error": str(e)
        }

    finally:
        cursor.close()
        conexion.close()



# --- USUARIOS ---

def logout(user_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("logout", [user_id])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def actualizar_perfil(user_id, nombre, email, password):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("actualizarPerfil", [user_id, nombre, email, password])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def gestionar_usuarios():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("gestionarUsuarios")
        result = [r.fetchall() for r in cursor.stored_results()]
        return {"success": True, "data": result[0] if result else []}
    except Exception as e:
        # En consultas SELECT no hace falta rollback, pero no estorba
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

# --- EVENTOS ---

def crear_evento(titulo, fecha, ubicacion, capacidad, descripcion, categoria, org_id,url):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cat = str(categoria).strip() if categoria is not None else ""
        cursor.callproc("crearEvento", [titulo, fecha, ubicacion, capacidad, descripcion, cat, org_id,url])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def editar_evento(evento_id, titulo, fecha, ubicacion, capacidad, descripcion, categoria,url):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        # El SP editarEvento debe incluir SET categoria = p_categoria (ver peje_tickets.sql).
        cat = str(categoria).strip() if categoria is not None else ""
        cursor.callproc("editarEvento", [evento_id, titulo, fecha, ubicacion, capacidad, descripcion, cat,url])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def eliminar_evento(evento_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("eliminarEvento", [evento_id])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def obtener_detalles_evento(evento_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("obtenerDetalles", [evento_id])
        result = [r.fetchall() for r in cursor.stored_results()]
        # Retornamos el primer elemento directamente porque es un solo evento
        return {"success": True, "data": result[0][0] if result and result[0] else None}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

# --- REPORTES Y NOTIFICACIONES ---



def enviar_notificacion(usuario_id, mensaje):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("enviarNotificacion", [usuario_id, mensaje])
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()


def supervisar_eventos():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("supervisarEventos", [])
        result = [r.fetchall() for r in cursor.stored_results()]
        rows = result[0] if result else []
        return {"success": True, "data": rows}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

# nuevos procedimientos aÑadindo 

def administrar_boletos(evento_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("administrarBoletos", [evento_id])
        result = [r.fetchall() for r in cursor.stored_results()]
        rows = result[0] if result else []
        return {"success": True, "data": rows}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def consultar_ventas(organizador_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("consultarVentas", [organizador_id])
        result = [r.fetchall() for r in cursor.stored_results()]
        rows = result[0] if result else []
        return {"success": True, "data": rows}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def validar_qr(codigo_qr):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("validarQR", [codigo_qr])
        result = [r.fetchall() for r in cursor.stored_results()]
        rows = result[0] if result else []
        return {"success": True, "data": rows}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

        # Para Reportes e Impresión (Ambos Roles)



#Procedimientos de Acción 
def actualizar_estado(evento_id, nuevo_estado):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("actualizarEstado", [evento_id, nuevo_estado])
        #  IMPORTANTE: Modifica datos, el commit es obligatorio
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def generar_boletos(evento_id, precio):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("generarBoletos", [evento_id, precio])
        #  IMPORTANTE: Inserta los boletos, el commit es obligatorio
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def marcar_usado(boleto_id):
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("marcarUsado", [boleto_id])
        #IMPORTANTE: Modifica datos, el commit es obligatorio
        conexion.commit()
        return {"success": True}
    except Exception as e:
        conexion.rollback()
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()




def ver_todas_las_ordenes():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)

    try:
        cursor.callproc("ver_todas_las_ordenes")

        data = []
        for result in cursor.stored_results():
            data = result.fetchall()

        return {
            "success": True,
            "ordenes": data
        }

    except Exception as e:
        return {
            "success": False,
            "error": str(e)
        }

    finally:
        cursor.close()
        conexion.close()

def ver_todos_los_pagos():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)

    try:
        cursor.callproc("ver_todos_los_pagos")

        data = []
        for result in cursor.stored_results():
            data = result.fetchall()

        return {
            "success": True,
            "pagos": data
        }

    except Exception as e:
        return {
            "success": False,
            "error": str(e)
        }

    finally:
        cursor.close()
        conexion.close()


def generar_reporte_pagos():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("generarReportPagos", [])
        result = [r.fetchall() for r in cursor.stored_results()]
        return {"success": True, "data": result[0] if result else []}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()

def generar_reporte_ventas():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        # Ahora llamamos al procedimiento sin enviarle parámetros
        cursor.callproc("generarReportVentas", [])
        result = [r.fetchall() for r in cursor.stored_results()]
        return {"success": True, "data": result[0] if result else []}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()


def obtener_datos_grafica_boletos_cantidad():
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)

    try:
        cursor.callproc("obtener_datos_grafica_boletos_cantidad")

        data = []
        for result in cursor.stored_results():
            data = result.fetchall()

        return {
            "success": True,
            "data": data
        }

    except Exception as e:
        return {
            "success": False,
            "error": str(e)
        }

    finally:
        cursor.close()
        conexion.close()


def obtener_boletos_validos_por_evento():
    """
    Solo lectura: cuenta por evento los boletos con estado 'Vendido' y asiento válido.
    Depende del SP obtenerBoletosValidosPorEvento en la base de datos.
    """
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("obtenerBoletosValidosPorEvento", [])
        data = []
        for result in cursor.stored_results():
            data = result.fetchall()
        return {"success": True, "data": data}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()


def obtener_precio_boletos_eventos():
    """
    Solo lectura: obtiene precio actual por evento usando el SP obtenerPrecioBoletosEventos.
    """
    conexion = get_connection()
    cursor = conexion.cursor(dictionary=True)
    try:
        cursor.callproc("obtenerPrecioBoletosEventos", [])
        data = []
        for result in cursor.stored_results():
            data = result.fetchall()
        return {"success": True, "data": data}
    except Exception as e:
        return {"success": False, "error": str(e)}
    finally:
        cursor.close()
        conexion.close()