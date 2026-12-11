import streamlit as st


def apply_styles():
    st.markdown("""
    <style>
        .stApp {
            background-color: #f4f7fb;
            color: #102a43;
        }

        [data-testid="stSidebar"] {
            background-color: #102a43;
        }

        [data-testid="stSidebar"] * {
            color: white;
        }

        [data-testid="stMetric"] {
            background-color: white;
            border: 1px solid #dbe4ed;
            border-left: 5px solid #168b91;
            padding: 20px;
            border-radius: 10px;
        }

        .stButton > button {
            background-color: #168b91;
            color: white;
            border-radius: 8px;
            border: none;
        }

        h1, h2, h3 {
            color: #102a43;
        }
    </style>
    """, unsafe_allow_html=True)