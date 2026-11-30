From: Patrick Vogelaar <patrick.vogelaar@belden.com>
Subject: [meta-webserver][scarthgap][PATCH v2 0/5] nginx: fix nginx2root
 related CVEs
Date: Mon, 30 Nov 2026 12:26:34 +0100
Message-Id: <20261130-fix_nginx2root-v2-0-d5bc7476bdab@belden.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGpdDWsC/3WOQQ7CIBREr9KwFlMginXlPQgxQH9bjIUGEGua3
 l1a1y5fMvNmFhQhWIjoWi0oQLbReleAHipkBuV6wLYtjGhNz4RQhjs7311v3UyD9wlTcyGNNpy
 bpkOlNAUoiV0o5I/jSz/ApM0iRkgKv0GX1QxBimhUSEOvJrmVBxuTD5/9TCab4u9uJrjGRLOaM
 QotP/GbhmcL7mj8iOS6rl9biWRL2gAAAA==
X-Change-ID: 20261123-fix_nginx2root-2c819bc77c9f
To: openembedded-devel@lists.openembedded.org
Cc: Patrick Vogelaar <patrick.vogelaar@belden.com>, 
 patrick.vogelaar.dev@mailbox.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796037998; l=1655;
 i=patrick.vogelaar@belden.com; s=20240201; h=from:subject:message-id;
 bh=E0bJpOhnREpCqfGaGHBhW60n900N+skCxszRMaTefwk=;
 b=ImXB7ytItSjeqgfQBJyI5aq9wJnWNeKUJN+fSo7evWhonKMEg5OLgmsSXZmUcJiktbhESklOX
 iAl0pQVbD20ACKLCJBfgbMGQ/A7VyYBHIrFtNlr0j6kCHkC/8SZ7QH+
X-Developer-Key: i=patrick.vogelaar@belden.com; a=ed25519;
 pk=w0QU8RmOR3hQv1DxMcz6KmySeE8yqbvO0xC1ZSSUNqY=
X-Endpoint-Received: by B4 Relay for patrick.vogelaar@belden.com/20240201 with auth_id=125
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

this patch set fixes the 5 CVEs listed in nginx2root [0] fox nginx 1.26:

* CVE-2026-123007
* CVE-2026-123634
* CVE-2026-123633
* CVE-2026-121810
* CVE-2026-113425

[0] https://nginx2root.com/

Changes in v2:
- Add missing space for CVE tag.
- Link to v1: https://patch.msgid.link/20261123-fix_nginx2root-v1-0-1b30332ed757@belden.com

Signed-off-by: Patrick Vogelaar <patrick.vogelaar@belden.com>
---
Patrick Vogelaar (5):
      nginx: fix for CVE-2026-123007
      nginx: fix for CVE-2026-123634
      nginx: fix for CVE-2026-123633
      nginx: fix for CVE-2026-121810
      nginx: fix for CVE-2026-113425

 .../nginx/nginx-1.26.3/CVE-2026-113425-01.patch    |  94 ++++++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-113425-02.patch    |  44 +++++++
 .../nginx/nginx-1.26.3/CVE-2026-113425-03.patch    |  87 +++++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-113425-04.patch    |  72 +++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-113425-05.patch    | 116 +++++++++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-121810.patch       |  70 +++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-123007.patch       |  95 ++++++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-123633.patch       |  52 ++++++++
 .../nginx/nginx-1.26.3/CVE-2026-123634-01.patch    |  75 +++++++++++
 .../nginx/nginx-1.26.3/CVE-2026-123634-02.patch    | 139 +++++++++++++++++++++
 meta-webserver/recipes-httpd/nginx/nginx_1.26.3.bb |  14 ++-
 11 files changed, 857 insertions(+), 1 deletion(-)
---
base-commit: 2db6aece32c7f8ebf6015b468e1b4e21de072e3b
change-id: 20261123-fix_nginx2root-2c819bc77c9f

Best regards,
--  
Patrick Vogelaar <patrick.vogelaar@belden.com>

