"""
seed_data.py — One-time database seeder
Run once before starting the server: python seed_data.py
"""

from database import create_tables, seed_from_json

if __name__ == "__main__":
    print("🌱 Creating database tables...")
    create_tables()
    print("   Tables created ✅")
    print("🌱 Seeding schemes and facilities...")
    seed_from_json()
    print("✅ Database seeded successfully!")
    print("   Next: python train_risk_model.py")
    print("   Then: uvicorn main:app --host 0.0.0.0 --port 8000 --reload")
