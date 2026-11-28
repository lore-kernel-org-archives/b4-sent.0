From: Christopher Lusk <clusk@northecho.dev>
Date: Sat, 28 Nov 2026 16:30:55 -0500
Subject: [PATCH 1/2] landlock: Document TSYNC in the inheritance section
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-tsync-v1-1-31f0c0cef500@northecho.dev>
References: <20261128-b4-tsync-v1-0-31f0c0cef500@northecho.dev>
In-Reply-To: <20261128-b4-tsync-v1-0-31f0c0cef500@northecho.dev>
To: =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>
Cc: =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-security-module@vger.kernel.org, 
 linux-doc@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795901459; l=1451;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=+u382Ep/wjkZBF5qzyvIbk+4xB01ZtYook7uDk9DTUI=;
 b=LSZOhvsDIGLPBjGhlZIvoerNQ68m2HHyig4Cs5XyCPQjVHTz0TmABDfZBGJt9RNUcIqtEBISn
 q3o2+QxasQqAkg3echacNIQqrDo0NjFmkmYy42eKrwq5ZDXoZ3JdHRB
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The inheritance section says that a thread's Landlock rules are not
applied to its sibling threads, which is no longer the whole story since
LANDLOCK_RESTRICT_SELF_TSYNC (ABI 8).  Mention the flag, and that a
process forked or a program executed by a sibling before it is
restricted is not affected.

Found with LLM-driven testing of TSYNC.

Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
 Documentation/userspace-api/landlock.rst | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/userspace-api/landlock.rst b/Documentation/userspace-api/landlock.rst
index 7cc5fde48262..d40915c34cd2 100644
--- a/Documentation/userspace-api/landlock.rst
+++ b/Documentation/userspace-api/landlock.rst
@@ -467,7 +467,9 @@ Documentation/userspace-api/seccomp_filter.rst) or any other LSM dealing with
 task's :manpage:`credentials(7)`.  For instance, one process's thread may apply
 Landlock rules to itself, but they will not be automatically applied to other
 sibling threads (unlike POSIX thread credential changes, cf.
-:manpage:`nptl(7)`).
+:manpage:`nptl(7)`), unless ``LANDLOCK_RESTRICT_SELF_TSYNC`` is used.  Even
+then, a process forked or a program executed by a sibling before it is
+restricted is not affected.
 
 When a thread sandboxes itself, we have the guarantee that the related security
 policy will stay enforced on all this thread's descendants.  This allows

-- 
2.56.1

