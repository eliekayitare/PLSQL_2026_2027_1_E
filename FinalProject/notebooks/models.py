"""The two rating-prediction methods compared in notebook 02.

Method A  BASELINE_MEAN : the prediction for a movie is the mean rating it had in the training period
          (the "last known value" idea: no learning, no user information).
Method B  ITEM_KNN      : item-based collaborative filtering. A viewer's rating of movie i is predicted
          from the ratings the same viewer gave to the 30 most similar movies
          (cosine similarity on mean-centred ratings, shrunk when few viewers rated both).

Both work on a dense viewers x movies matrix (943 x 1682 is small), so every prediction is one matrix product.
"""
import numpy as np


def temporal_split(df, frac=0.8):
    """Oldest `frac` of the ratings = training, newest = test (we predict the FUTURE)."""
    df = df.sort_values(["rated_at", "viewer_id", "movie_id"], kind="mergesort").reset_index(drop=True)
    cut = int(len(df) * frac)
    return df.iloc[:cut], df.iloc[cut:]


def index_maps(df):
    users = {u: i for i, u in enumerate(sorted(df["viewer_id"].unique()))}
    items = {m: i for i, m in enumerate(sorted(df["movie_id"].unique()))}
    return users, items


def to_matrix(df, users, items):
    R = np.zeros((len(users), len(items)), dtype=np.float32)
    ui = df["viewer_id"].map(users).to_numpy()
    ii = df["movie_id"].map(items).to_numpy()
    ok = ~(np.isnan(ui.astype(float)) | np.isnan(ii.astype(float)))
    R[ui[ok].astype(int), ii[ok].astype(int)] = df["rating"].to_numpy()[ok]
    return R


def baseline_matrix(R):
    """Method A: every viewer gets the movie's training mean (global mean for unseen movies)."""
    M = (R > 0)
    n = M.sum(0)
    glob = R[M].mean()
    item_mean = np.where(n > 0, R.sum(0) / np.maximum(n, 1), glob)
    return np.tile(item_mean, (R.shape[0], 1)).astype(np.float32)


def knn_matrix(R, k=30, shrink=25.0):
    """Method B: item-based kNN. Returns (prediction matrix, boolean matrix 'prediction is supported')."""
    M = (R > 0).astype(np.float32)
    n_u = M.sum(1)
    glob = R[R > 0].mean()
    user_mean = np.where(n_u > 0, R.sum(1) / np.maximum(n_u, 1), glob).astype(np.float32)
    Rc = (R - user_mean[:, None]) * M                      # centred, 0 where not rated

    num = Rc.T @ Rc                                        # item x item
    norms = np.sqrt((Rc ** 2).sum(0))
    denom = np.outer(norms, norms)
    S = np.divide(num, denom, out=np.zeros_like(num), where=denom > 0)
    co = M.T @ M                                           # viewers who rated both items
    S = S * (co / (co + shrink))                           # distrust similarities built on few viewers
    np.fill_diagonal(S, 0.0)
    S[S < 0] = 0.0                                         # only positively similar movies vote

    if k < S.shape[0]:                                     # keep the k nearest neighbours of each item
        drop = np.argpartition(-S, k, axis=0)[k:, :]
        np.put_along_axis(S, drop, 0.0, axis=0)

    numer = Rc @ S
    denom_p = M @ np.abs(S)
    supported = denom_p > 1e-9
    pred = user_mean[:, None] + np.divide(numer, denom_p, out=np.zeros_like(numer), where=supported)
    return np.clip(pred, 1.0, 5.0), supported


def knn_with_fallback(R, k=30, shrink=25.0):
    """Method B where it has neighbours, the movie mean elsewhere."""
    pred, supported = knn_matrix(R, k, shrink)
    return np.where(supported, pred, baseline_matrix(R))


def rmse_mae(P, test, users, items):
    ui = test["viewer_id"].map(users)
    ii = test["movie_id"].map(items)
    keep = ui.notna() & ii.notna()                         # viewers / movies never seen in training are skipped
    y = test.loc[keep, "rating"].to_numpy(dtype=float)
    p = P[ui[keep].astype(int).to_numpy(), ii[keep].astype(int).to_numpy()].astype(float)
    err = p - y
    return float(np.sqrt(np.mean(err ** 2))), float(np.mean(np.abs(err))), int(keep.sum())


def top_n(P, R, item_ids, eligible, n=20):
    """Top-n unseen movies per viewer. `eligible` = boolean per item (enough ratings, active).
    Returns a list of (viewer_index, movie_id, predicted_rating)."""
    out = []
    score = np.where((R > 0) | (~eligible[None, :]), -np.inf, P)
    for u in range(score.shape[0]):
        order = np.argsort(-score[u])[:n]
        for j in order:
            if np.isfinite(score[u, j]):
                out.append((u, int(item_ids[j]), float(P[u, j])))
    return out
