From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:30 +0100
Subject: [meta-python][PATCH 01/12] python3-tinycss2: add missing runtime
 dependency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-1-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=774;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=gC6N87522JkLiq7HsPDe1xFZu5DrYssKf43h1/sbGXk=;
 b=2k0zuN+kCXi9FSTrPYkQao6TJ+MfrX6a9I8EviRVyc0lPRum47H1vG8ZIqPvlqpn2o8GOGQ+D
 UIzT0T+d0FOCxhYuGK5LZW8pNHfdwxOOWHqX2UqsBd5C6GeTgu5G/PX
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tinycss2 imports webencodings.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 meta-python/recipes-devtools/python/python3-tinycss2_1.5.1.bb | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-tinycss2_1.5.1.bb b/meta-python/recipes-devtools/python/python3-tinycss2_1.5.1.bb
index 44bab1fd75..c0cdfbf65d 100644
--- a/meta-python/recipes-devtools/python/python3-tinycss2_1.5.1.bb
+++ b/meta-python/recipes-devtools/python/python3-tinycss2_1.5.1.bb
@@ -11,4 +11,6 @@ SRC_URI[sha256sum] = "d339d2b616ba90ccce58da8495a78f46e55d4d25f9fd71dfd526f07e7d
 
 inherit pypi python_flit_core
 
+RDEPENDS:${PN} += "python3-webencodings"
+
 BBCLASSEXTEND = "native nativesdk"

-- 
2.56.1

