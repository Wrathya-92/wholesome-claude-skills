"""XML-RPC helper for accounting-audit recipes.

Reads connection params from env vars:
  WSS_ODOO_URL, WSS_ODOO_DB, WSS_ODOO_USER, WSS_ODOO_PASSWORD

Provides a single `connect()` returning (uid, models_proxy) so each recipe can
do `uid, models = connect(); models.execute_kw(db, uid, pwd, ...)`.

Read-only by contract. The user `claude_readonly` is configured in Odoo with
groups that block write/unlink/create on accounting models. This is belt-and-
braces: the helper itself doesn't enforce; Odoo's ACL does.

Usage:
    python -m wholesome_claude_skills.accounting_audit.recipes._xmlrpc_helper

Or import:
    from _xmlrpc_helper import connect
    uid, models, db, pwd = connect()
    bsls = models.execute_kw(db, uid, pwd, 'account.bank.statement.line',
                              'search_read', [[('is_refund_line', '=', True)]],
                              {'fields': ['id', 'amount']})
"""
import os
import sys
import xmlrpc.client


REQUIRED_ENV = ['WSS_ODOO_URL', 'WSS_ODOO_DB', 'WSS_ODOO_USER', 'WSS_ODOO_PASSWORD']


def connect():
    missing = [k for k in REQUIRED_ENV if not os.environ.get(k)]
    if missing:
        raise SystemExit(
            f"Missing env vars: {', '.join(missing)}. "
            "Set them in your shell or pass via the wrapper script."
        )

    url = os.environ['WSS_ODOO_URL'].rstrip('/')
    db = os.environ['WSS_ODOO_DB']
    user = os.environ['WSS_ODOO_USER']
    pwd = os.environ['WSS_ODOO_PASSWORD']

    common = xmlrpc.client.ServerProxy(f'{url}/xmlrpc/2/common')
    uid = common.authenticate(db, user, pwd, {})
    if not uid:
        raise SystemExit(
            f"Authentication failed for user={user} db={db}. "
            "Verify the claude_readonly user exists and the password is correct."
        )

    models = xmlrpc.client.ServerProxy(f'{url}/xmlrpc/2/object')
    return uid, models, db, pwd


def smoke_test():
    """Connect + read 1 account record to confirm everything works."""
    uid, models, db, pwd = connect()
    accts = models.execute_kw(
        db, uid, pwd,
        'account.account', 'search_read',
        [[('deprecated', '=', False)]],
        {'fields': ['code', 'name'], 'limit': 1},
    )
    print(f"Connected. uid={uid}, db={db}, sample account: {accts[0] if accts else 'none'}")


if __name__ == '__main__':
    smoke_test()
