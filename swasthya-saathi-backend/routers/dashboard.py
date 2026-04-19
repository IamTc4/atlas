"""
routers/dashboard.py - Admin Command Center
Serves the district admin intelligence dashboard from static/admin.html
"""
from fastapi import APIRouter
from fastapi.responses import FileResponse, HTMLResponse
import os

router = APIRouter()

@router.get("/")
async def get_dashboard():
    """Serve the admin command center dashboard."""
    path = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "static", "admin.html"))
    if os.path.exists(path):
        return FileResponse(path)
    return HTMLResponse("<h1 style='font-family:sans-serif;padding:40px'>Admin dashboard loading... please refresh in a moment.</h1>")
