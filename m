From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:03 +0100
Subject: [meta-python][PATCH v2 01/11] python3-tinycss2: add missing
 runtime dependency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-1-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=774;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=gC6N87522JkLiq7HsPDe1xFZu5DrYssKf43h1/sbGXk=;
 b=9uvk9gXKpbcok6jwIrTFjPbWgy7Xb+9nqqmZckmSJLEddP7R/LBwzzrB6pL7A2D7edNBKUr9+
 Yey7IcU4n2OAZZBkKB2YsaONJwzSWOqtFre7sI5+AGFGmPPM7yT9IDf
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

