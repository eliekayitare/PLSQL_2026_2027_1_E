# Data

Download **MovieLens 100K** (free, public, GroupLens - University of Minnesota):
https://grouplens.org/datasets/movielens/100k/  ->  `ml-100k.zip`

Unzip it here so that you have `data/ml-100k/u.data`, `u.item`, `u.user`, `u.genre`, `u.occupation`.
The raw files are NOT committed to Git (see `.gitignore`); the database reads them through external tables.

Row-count check for the proposal and the report (run in a terminal):

    wc -l data/ml-100k/u.data data/ml-100k/u.item data/ml-100k/u.user
    # expected: 100000 u.data | 1682 u.item | 943 u.user
