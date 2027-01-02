From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Subject: [PATCH v2 0/2] insert-sys-cert: fix certificate comparison and
 System.map lookup
Date: Sat, 02 Jan 2027 14:45:22 +0300
Message-Id: <20270102-insert-sys-cert-fixes-v2-0-7dde0f044c1e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFLjOGsC/4WNSw6CQBBEr0J6bZv5kICuvIdhMYwNtJFPppFIC
 Hd3Bg/grl+6XtUGQoFJ4JptEGhh4XGIYE4Z+M4NLSE/IoNRplBaGeQhGjPKKujT0fCHBG1ZXKi
 2hvJGQ3SnQMcjqvfqx/Kun+TnVJYSHcs8hvUYXnTK/dtYNCq0tXE2V85Tmd/a3vHr7Mceqn3fv
 wzav97MAAAA
X-Change-ID: 20270102-insert-sys-cert-fixes-3879eb32e4f1
To: zohar@linux.ibm.com, dhowells@redhat.com, jarkko@kernel.org
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890323; l=924;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=OCrEjFZGezdsaJ0tadYvwhmwRZpccstPoWYol/PkoZQ=;
 b=VFnk7DZglqNOqOi0mk6xTIVqey0FC6vNK5ODAFHKJGWTz0vugPkz6xTL9eJZS5Gj2YVJtxn4t
 0w5SIWGHx6gAxxczETBUEIeoaQQwfkxmRlBMuAgZdK6MXXpzqS40+jU
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for scripts/insert-sys-cert.c:

- Compare stored and new certificates with memcmp() instead of strncmp(),
  so DER data containing NUL bytes is compared in full.
- Match System.map symbol names exactly instead of with strstr(), so
  system_extra_cert is not confused with system_extra_cert_used.

---
Changes in v2:
- Update author and Signed-off-by email address; no code changes.
v1: https://lore.kernel.org/all/20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com/

---
Emir Faruk Topal (2):
      insert-sys-cert: compare certificates with memcmp()
      insert-sys-cert: match System.map symbol names exactly

 scripts/insert-sys-cert.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-insert-sys-cert-fixes-3879eb32e4f1

Best regards,
--  
Emir Faruk Topal <topalemirfaruk1@gmail.com>

