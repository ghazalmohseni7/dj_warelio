from datetime import datetime


def get_pyinstrument_filename(request, session, renderer):
    path = request.get_full_path().replace("/", "_")[:100]
    ext = renderer.output_file_extension
    temp_today = str(datetime.now().strftime("%Y%m%d_%H%M%S"))
    temp_filename = f"{temp_today}_{request.method}_{session.duration}{path}.{ext}"
    filename = temp_filename.replace('?', '_').replace('=', '_')
    return filename
