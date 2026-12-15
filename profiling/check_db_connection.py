from django.db import connection
from django.http.response import JsonResponse
from rest_framework.decorators import api_view
@api_view(['GET'])
def inspect_database_connection(request):
    connection.ensure_connection()

    with connection.cursor() as cursor:
        cursor.execute("SELECT pg_backend_pid()")
        backend_pid = cursor.fetchone()[0]

    return JsonResponse({
        "backend_pid": backend_pid,
        "connection_vendor": connection.vendor,
        "conn_max_age": connection.settings_dict["CONN_MAX_AGE"],
        "connection_is_usable": connection.is_usable(),
    })

# Temporary endpoint for investigating Django's database connection lifecycle.
# Returns the PostgreSQL backend PID to help identify connection reuse
# across consecutive HTTP requests.