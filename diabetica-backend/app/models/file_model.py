# def format_file_helper(file) -> dict:
#     # print("file: ",file)
#     return {
#     "id": str(file["_id"]),
#     "filename": file["filename"],
#     "original_name": file.get("original_name"),
#     "user_id": str(file.get("user_id")),
#     "size": file.get("size", 0),
#     "created_at": file.get("created_at"),
#     "ml_result": {
#         "prediction": file.get("ml_result", {}).get("prediction"),
#         "disease_ratio": file.get("ml_result", {}).get("disease_ratio"),
#         "confidence": file.get("ml_result", {}).get("confidence")
#     }
#     }
def format_file_helper(file) -> dict:
    ml = file.get("ml_result", {}) or {}
    metrics = ml.get("metrics", {}) or {}
    return {
        "id": str(file["_id"]),
        "filename": file["filename"],
        "original_name": file.get("original_name"),
        "user_id": str(file.get("user_id")),
        "size": file.get("size", 0),
        "created_at": file.get("created_at"),
        "ml_result": {
            "prediction":    ml.get("prediction"),
            "risk_level":    ml.get("risk_level"),
            "disease_ratio": ml.get("disease_ratio"),
            "confidence":    ml.get("confidence"),
            "metrics": {
                "accuracy":    metrics.get("accuracy"),
                "sensitivity": metrics.get("sensitivity"),
                "specificity": metrics.get("specificity"),
                "precision":   metrics.get("precision"),
                "f1_score":    metrics.get("f1_score"),
            }
        }
    }