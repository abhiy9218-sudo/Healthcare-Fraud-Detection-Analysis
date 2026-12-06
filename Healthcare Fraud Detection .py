# importing libraris and loading the dataset 
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import (
    classification_report,
    confusion_matrix,
    roc_auc_score,
    average_precision_score,
    precision_recall_curve,
    roc_curve
)

df = pd.read_csv("C:\Project_Dataset\MedicalHealthcare Industry\Healthcare Fraud Detection.csv")

print("Dataset shape:", df.shape)
print(df.head())
print(df.info())

# data quality analysis 

print("\nMissing values:")
print(df.isnull().sum().sort_values(ascending=False))

print("\nDuplicate rows:", df.duplicated().sum())
print("Duplicate Claim IDs:", df["Claim_ID"].duplicated().sum())

print("\nFraud distribution:")
print(df["Is_Fraud"].value_counts())

print("\nFraud percentage:")
print(df["Is_Fraud"].value_counts(normalize=True).mul(100).round(2))

print("\nNumeric summary:")
print(df.describe().T)

print("\nDate range:")
df["Claim_Submission_Date"] = pd.to_datetime(
    df["Claim_Submission_Date"],
    errors="coerce"
)

print(df["Claim_Submission_Date"].min())
print(df["Claim_Submission_Date"].max())


# cleaning the dataset
 
df["Insurance_Type"] = df["Insurance_Type"].fillna("Unknown")
df["Provider_Specialty"] = df["Provider_Specialty"].fillna("Unknown")

df["Prior_Visits_12m"] = df["Prior_Visits_12m"].fillna(
    df["Prior_Visits_12m"].median()
)

df["Procedure_Code"] = df["Procedure_Code"].astype(str)
df["Diagnosis_Code"] = df["Diagnosis_Code"].astype(str)

df["Claim_Gap"] = (
    df["Claim_Amount"] - df["Approved_Amount"]
)

df["Approval_Rate"] = np.where(
    df["Claim_Amount"] > 0,
    df["Approved_Amount"] / df["Claim_Amount"],
    0
)

df["Claim_Year"] = df["Claim_Submission_Date"].dt.year
df["Claim_Month_Number"] = df["Claim_Submission_Date"].dt.month
df["Claim_Month"] = df["Claim_Submission_Date"].dt.to_period("M").astype(str)

print(df.isnull().sum())

# Create analytical groups
df["Age_Group"] = pd.cut(
    df["Patient_Age"],
    bins=[0, 17, 29, 44, 59, 74, np.inf],
    labels=["0-17", "18-29", "30-44", "45-59", "60-74", "75+"]
)

df["Delay_Group"] = pd.cut(
    df["Days_Between_Service_and_Claim"],
    bins=[-1, 7, 14, 30, np.inf],
    labels=["0-7 Days", "8-14 Days", "15-30 Days", "31+ Days"]
)

df["Claim_Amount_Band"] = pd.cut(
    df["Claim_Amount"],
    bins=[0, 300, 500, 750, 1000, np.inf],
    labels=[
        "Up to 300",
        "301-500",
        "501-750",
        "751-1000",
        "Above 1000"
    ]
)

df["Fraud_Label"] = df["Is_Fraud"].map({
    0: "Non-Fraud",
    1: "Fraud"
})

# calculate KPIs

total_claims = df["Claim_ID"].nunique()
fraud_claims = df.loc[df["Is_Fraud"] == 1, "Claim_ID"].nunique()
fraud_rate = fraud_claims / total_claims * 100
total_claim_amount = df["Claim_Amount"].sum()
approved_amount = df["Approved_Amount"].sum()
suspected_fraud_amount = df.loc[
    df["Is_Fraud"] == 1,
    "Claim_Amount"
].sum()

print(f"Total claims: {total_claims:,}")
print(f"Fraud claims: {fraud_claims:,}")
print(f"Fraud rate: {fraud_rate:.2f}%")
print(f"Total claim amount: ${total_claim_amount:,.2f}")
print(f"Approved amount: ${approved_amount:,.2f}")
print(f"Suspected fraud amount: ${suspected_fraud_amount:,.2f}")

# Fraud summary by category 
def fraud_summary(data, group_column):
    result = (
        data.groupby(group_column, dropna=False)
        .agg(
            Total_Claims=("Claim_ID", "nunique"),
            Fraud_Claims=("Is_Fraud", "sum"),
            Total_Claim_Amount=("Claim_Amount", "sum"),
            Average_Claim_Amount=("Claim_Amount", "mean")
        )
        .reset_index()
    )

    result["Fraud_Rate"] = (
        result["Fraud_Claims"] /
        result["Total_Claims"] * 100
    )

    return result.sort_values(
        "Fraud_Rate",
        ascending=False
    )

print(fraud_summary(df, "Provider_Specialty"))
print(fraud_summary(df, "Insurance_Type"))
print(fraud_summary(df, "Patient_State"))
print(fraud_summary(df, "Visit_Type"))
print(fraud_summary(df, "Claim_Status"))

# creating visualizations 
# Fraud distribution 
plt.figure(figsize=(7, 5))

sns.countplot(
    data=df,
    x="Fraud_Label",
    hue="Fraud_Label",
    palette=["#2E86C1", "#E74C3C"],
    legend=False
)

plt.title("Fraud and Non-Fraud Claim Distribution")
plt.xlabel("Claim Category")
plt.ylabel("Number of Claims")
plt.tight_layout()
plt.show()

# claim - amount comparison 
plt.figure(figsize=(8, 5))

sns.boxplot(
    data=df,
    x="Fraud_Label",
    y="Claim_Amount",
    hue="Fraud_Label",
    palette=["#2E86C1", "#E74C3C"],
    legend=False,
    showfliers=False
)

plt.title("Claim Amount: Fraud vs Non-Fraud")
plt.xlabel("Claim Category")
plt.ylabel("Claim Amount")
plt.tight_layout()
plt.show()

# Fraud rate by specialty 
specialty = fraud_summary(
    df,
    "Provider_Specialty"
).sort_values("Fraud_Rate")

plt.figure(figsize=(10, 6))

sns.barplot(
    data=specialty,
    x="Fraud_Rate",
    y="Provider_Specialty",
    color="#E74C3C"
)

plt.title("Fraud Rate by Provider Specialty")
plt.xlabel("Fraud Rate (%)")
plt.ylabel("Provider Specialty")
plt.tight_layout()
plt.show()

# Monthly fraud trend 
monthly = (
    df.groupby("Claim_Month")
    .agg(
        Total_Claims=("Claim_ID", "nunique"),
        Fraud_Claims=("Is_Fraud", "sum")
    )
    .reset_index()
)

monthly["Fraud_Rate"] = (
    monthly["Fraud_Claims"] /
    monthly["Total_Claims"] * 100
)

plt.figure(figsize=(14, 6))

sns.lineplot(
    data=monthly,
    x="Claim_Month",
    y="Fraud_Rate",
    marker="o",
    color="#C0392B"
)

plt.title("Monthly Healthcare Fraud Rate")
plt.xlabel("Claim Month")
plt.ylabel("Fraud Rate (%)")
plt.xticks(rotation=90)
plt.tight_layout()
plt.show()

# Correlation heatmap 
numeric_columns = [
    "Patient_Age",
    "Claim_Amount",
    "Approved_Amount",
    "Days_Between_Service_and_Claim",
    "Number_of_Claims_Per_Provider_Monthly",
    "Length_of_Stay",
    "Chronic_Condition_Flag",
    "Prior_Visits_12m",
    "Claim_Gap",
    "Approval_Rate",
    "Is_Fraud"
]

plt.figure(figsize=(12, 8))

sns.heatmap(
    df[numeric_columns].corr(),
    annot=True,
    fmt=".2f",
    cmap="coolwarm",
    center=0
)

plt.title("Correlation Matrix")
plt.tight_layout()
plt.show()