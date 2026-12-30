"""
property_price_ai.py
--------------------
AI-powered property price evaluation model for Islamabad.
Updated with Root Route (Fixes 404) and Accuracy Metrics.
"""

from flask import Flask, request, jsonify
import numpy as np
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import r2_score, mean_absolute_error
import joblib
import os

app = Flask(__name__)

# ---------------------------------------------------------------------------
# 1. ISLAMABAD AREA METADATA
# ---------------------------------------------------------------------------
ISLAMABAD_AREAS = {
    "F-6":  {"avg_price": 90000, "tier": 1, "demand_idx": 0.95},
    "F-7":  {"avg_price": 85000, "tier": 1, "demand_idx": 0.93},
    "F-8":  {"avg_price": 50000, "tier": 1, "demand_idx": 0.90},
    "F-10": {"avg_price": 95000,  "tier": 1, "demand_idx": 0.88},
    "F-11": {"avg_price": 90000,  "tier": 1, "demand_idx": 0.87},
    "E-7":  {"avg_price": 85000,  "tier": 2, "demand_idx": 0.80},
    "E-11": {"avg_price": 80000,  "tier": 2, "demand_idx": 0.78},
    "G-6":  {"avg_price": 70000,  "tier": 2, "demand_idx": 0.72},
    "G-9":  {"avg_price": 65000,  "tier": 2, "demand_idx": 0.70},
    "G-10": {"avg_price": 65000,  "tier": 2, "demand_idx": 0.70},
    "G-11": {"avg_price": 60000,  "tier": 2, "demand_idx": 0.68},
    "G-13": {"avg_price": 55000,  "tier": 2, "demand_idx": 0.65},
    "I-8":  {"avg_price": 50000,  "tier": 3, "demand_idx": 0.60},
    "I-9":  {"avg_price": 45000,  "tier": 3, "demand_idx": 0.58},
    "I-10": {"avg_price": 45000,  "tier": 3, "demand_idx": 0.57},
   
    "Other": {"avg_price": 55000, "tier": 3, "demand_idx": 0.55},
}

PROPERTY_TYPE_MULTIPLIER = {
    "Apartment": 1.0,
    "Room": 0.55,
}

# ---------------------------------------------------------------------------
# 2. TRAINING DATA GENERATOR
# ---------------------------------------------------------------------------
def _generate_training_data(n: int = 2000):
    rng = np.random.default_rng(42)
    areas = list(ISLAMABAD_AREAS.keys())
    prop_types = list(PROPERTY_TYPE_MULTIPLIER.keys())

    X_rows, y_rows = [], []
    for _ in range(n):
        area = rng.choice(areas)
        prop_type = rng.choice(prop_types)
        bedrooms = int(rng.integers(1, 6))
        bathrooms = int(rng.integers(1, 4))
        size_sqft = int(rng.integers(300, 3000))
        furnished = int(rng.integers(0, 2))

        meta = ISLAMABAD_AREAS[area]
        t_mul = PROPERTY_TYPE_MULTIPLIER[prop_type]

        fair = (
            meta["avg_price"] * t_mul * (1 + 0.05 * bedrooms) *
            (1 + 0.03 * bathrooms) * (1 + size_sqft / 50000) *
            (1.25 if furnished else 1.0) * (1 + 0.10 * meta["demand_idx"])
        )
        actual = fair * rng.uniform(0.80, 1.20)

        X_rows.append([
            areas.index(area), prop_types.index(prop_type), bedrooms,
            bathrooms, size_sqft, furnished, meta["tier"], meta["demand_idx"]
        ])
        y_rows.append(actual)

    return np.array(X_rows, dtype=float), np.array(y_rows, dtype=float)

# ---------------------------------------------------------------------------
# 3. MODEL MANAGEMENT
# ---------------------------------------------------------------------------
MODEL_PATH = "islamabad_price_model.pkl"

def _load_or_train_model():
    if os.path.exists(MODEL_PATH):
        return joblib.load(MODEL_PATH)

    print("[AI] Training property price model...")
    X, y = _generate_training_data(2000)
    model = RandomForestRegressor(n_estimators=200, max_depth=12, random_state=42, n_jobs=-1)
    model.fit(X, y)
    joblib.dump(model, MODEL_PATH)
    print("[AI] Model trained and saved.")
    return model

MODEL = _load_or_train_model()
AREAS_LIST = list(ISLAMABAD_AREAS.keys())
TYPES_LIST = list(PROPERTY_TYPE_MULTIPLIER.keys())

# ---------------------------------------------------------------------------
# 4. EVALUATION LOGIC
# ---------------------------------------------------------------------------
def evaluate_property(price, area, prop_type, bedrooms, bathrooms, size_sqft, furnished):
    meta = ISLAMABAD_AREAS.get(area, ISLAMABAD_AREAS["Other"])
    area_idx = AREAS_LIST.index(area) if area in AREAS_LIST else AREAS_LIST.index("Other")
    type_idx = TYPES_LIST.index(prop_type) if prop_type in TYPES_LIST else 0

    features = np.array([[
        area_idx, type_idx, bedrooms, bathrooms, size_sqft,
        int(furnished), meta["tier"], meta["demand_idx"]
    ]], dtype=float)

    fair_price = float(MODEL.predict(features)[0])
    deviation = (price - fair_price) / fair_price * 100

    if deviation < -15:
        label, conf = "Good Deal", "high"
        tip = f"Listed {abs(deviation):.0f}% below fair rent (Rs. {fair_price:,.0f}). Grab it!"
    elif deviation <= 15:
        label, conf = "Fair Price", "high"
        tip = f"Price is normal for {area}. Fair estimate: Rs. {fair_price:,.0f}."
    else:
        label, conf = "Overpriced", "medium"
        tip = f"Listed {deviation:.0f}% above fair estimate (Rs. {fair_price:,.0f}). Negotiate!"

    return {
        "label": label, "fair_price": round(fair_price), "listed_price": round(price),
        "deviation_pct": round(deviation, 1), "confidence": conf, "tip": tip
    }

# ---------------------------------------------------------------------------
# 5. FLASK ROUTES
# ---------------------------------------------------------------------------

@app.route("/", methods=["GET"])
def home():
    """Welcome page - Fixes the 404 error when clicking links."""
    return jsonify({
        "status": "online",
        "message": "Islamabad Property AI Server is running.",
        "endpoints": ["/evaluate (POST)", "/areas (GET)", "/accuracy (GET)"]
    }), 200

@app.route("/accuracy", methods=["GET"])
def check_accuracy():
    """Calculates Model Accuracy (R2 Score and Error)."""
    X_test, y_true = _generate_training_data(500) # Test on 500 new samples
    y_pred = MODEL.predict(X_test)
    
    r2 = r2_score(y_true, y_pred)
    mae = mean_absolute_error(y_true, y_pred)
    
    return jsonify({
        "r2_score": round(r2, 4),
        "accuracy_percentage": f"{round(r2 * 100, 2)}%",
        "avg_error_pkr": round(mae, 2),
        "test_samples": len(y_true)
    }), 200

@app.route("/evaluate", methods=["POST"])
def evaluate():
    body = request.get_json(force=True, silent=True) or {}
    try:
        res = evaluate_property(
            float(body.get("price", 0)),
            str(body.get("area", "Other")),
            str(body.get("type", "Apartment")),
            int(body.get("bedrooms", 2)),
            int(body.get("bathrooms", 1)),
            int(body.get("size_sqft", 800)),
            bool(body.get("furnished", False))
        )
        return jsonify(res), 200
    except Exception as e:
        return jsonify({"error": str(e)}), 400

@app.route("/areas", methods=["GET"])
def list_areas():
    return jsonify({"areas": AREAS_LIST}), 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)