<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Add New User - Moto Sales</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            background-color: #f4f6f9;
            margin: 0;
            padding: 20px;
            color: #333;
        }
        .form-container {
            max-width: 550px;
            margin: 0 auto;
            background: #ffffff;
            padding: 25px 30px;
            border-radius: 8px;
            box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
        }
        h2 {
            margin-top: 0;
            color: #1e293b;
            border-bottom: 2px solid #e2e8f0;
            padding-bottom: 10px;
        }
        .form-group {
            margin-bottom: 15px;
        }
        label {
            display: block;
            font-weight: bold;
            margin-bottom: 6px;
            font-size: 14px;
            color: #1e293b;
        }
        input, select {
            width: 100%;
            padding: 10px;
            border: 1px solid #cbd5e1;
            border-radius: 5px;
            font-size: 14px;
            box-sizing: border-box;
        }
        input:focus, select:focus {
            outline: none;
            border-color: #0284c7;
            box-shadow: 0 0 0 2px rgba(2, 132, 199, 0.15);
        }
        .hint {
            font-size: 12px;
            color: #64748b;
            margin-top: 4px;
        }
        .btn-group {
            display: flex;
            gap: 10px;
            margin-top: 20px;
        }
        button {
            flex: 1;
            padding: 11px;
            border: none;
            border-radius: 5px;
            font-size: 15px;
            font-weight: bold;
            cursor: pointer;
        }
        .btn-submit {
            background-color: #0284c7;
            color: #ffffff;
        }
        .btn-submit:hover {
            background-color: #0369a1;
        }
        .btn-reset {
            background-color: #e2e8f0;
            color: #334155;
        }
        .btn-reset:hover {
            background-color: #cbd5e1;
        }
        .btn-back a{
            background-color: #000000;
            color: #ffffff;
            text-decoration: none;
        }
        .btn-back:hover {
            background-color: #646464;
            text-decoration: none;
        }
    </style>
</head>
<body>

<div class="form-container">
    <h2>Register New User</h2>
    <form action="/insert-user" method="POST">
        
        <div class="form-group">
            <label for="user_id">USER_ID</label>
            <input type="number" id="user_id" name="USER_ID" placeholder="e.g., 101" min="1" required>
        </div>

        <div class="form-group">
            <label for="role_id">ROLE_ID</label>
            <select id="role_id" name="ROLE_ID" required>
                <option value="">-- Select Role --</option>
                <option value="1">1 - Admin</option>
                <option value="2">2 - Seller</option>
                <option value="3">3 - Buyer</option>
                <option value="4">4 - Staff</option>
            </select>
        </div>

        <div class="form-group">
            <label for="full_name">FULL_NAME</label>
            <input type="text" id="full_name" name="FULL_NAME" placeholder="e.g., Manish Menon" required>
        </div>

        <div class="form-group">
            <label for="username">USERNAME</label>
            <input type="text" id="username" name="USERNAME" placeholder="e.g., manish.menon" required>
            <div class="hint">Format: lowercase firstname.secondname</div>
        </div>

        <div class="form-group">
            <label for="email">EMAIL</label>
            <input type="email" id="email" name="EMAIL" placeholder="e.g., manish.menon@outlook.com" required>
        </div>

        <div class="form-group">
            <label for="phone">PHONE</label>
            <input type="tel" id="phone" name="PHONE" placeholder="e.g., +918684775048">
        </div>

        <div class="form-group">
            <label for="password_hash">PASSWORD</label>
            <input type="password" id="password_hash" name="PASSWORD_HASH" placeholder="Enter password" required>
        </div>

        <div class="form-group">
            <label for="created_at">CREATED_AT</label>
            <input type="datetime-local" id="created_at" name="CREATED_AT" step="1" required>
        </div>

        <div class="btn-group">
            <button type="submit" class="btn-submit">Save User</button>
            <button type="reset" class="btn-reset">Clear</button>
        </div>

    </form>
</div>

</body>
</html>
