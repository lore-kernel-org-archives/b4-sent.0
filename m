From: Christopher Lusk <clusk@northecho.dev>
Subject: [PATCH 0/2] landlock: Document and test TSYNC on sibling threads
Date: Sat, 28 Nov 2026 16:30:54 -0500
Message-Id: <20261128-b4-tsync-v1-0-31f0c0cef500@northecho.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MTQqAIBAG0KsM3zohRTK9SrToZ6rZWGhEId096
 B3gFWROwhmBChJfkmWPCKQrwrQNcWUlMwLB1KbR2rRqtOrMT5yUn4331jqr2aEiHIkXuf+q69/
 3A0rwAJhaAAAA
X-Change-ID: 20261128-b4-tsync-9d29944741e7
To: =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>
Cc: =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-security-module@vger.kernel.org, 
 linux-doc@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795901459; l=1318;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=SkKPMTzEiBGsxyZSyac6IkchkBHVxpNYWbS3vSjiqHQ=;
 b=E96v5IA+9SndHQVn92upNhjYHuu4AEcuk3lGpIMM2CNOSATnKKUjj6l5HcgaxvjKEaQ2fVMfN
 Jgd+5ZtjenIAAcoaZjr7j3elbt7gOhfSSpBavpjI5QKtxrO64608ANI
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The inheritance section of the userspace API guide still says that a
thread's rules are not applied to its sibling threads.  Patch 1 mentions
LANDLOCK_RESTRICT_SELF_TSYNC there, and that a process forked or a
program executed by a sibling before it is restricted is not affected.

Patch 2 checks that the siblings are actually restricted, including one
that switched UID with the raw setresuid(2).  The existing tests only
check the return value and no_new_privs.

Based on the Landlock next branch.  tsync_test passes 14/14 there and on
v7.4-rc4; without TSYNC, both new variants fail.  I did not build the
HTML documentation.

Found and drafted with LLM assistance, in QEMU experiments; I reviewed,
tested and edited the patches.

Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
Christopher Lusk (2):
      landlock: Document TSYNC in the inheritance section
      selftests/landlock: Check that TSYNC restricts sibling threads

 Documentation/userspace-api/landlock.rst      |   4 +-
 tools/testing/selftests/landlock/tsync_test.c | 129 ++++++++++++++++++++++++++
 2 files changed, 132 insertions(+), 1 deletion(-)
---
base-commit: bb872036147b78498276986ac54634fbc609efa3
change-id: 20261128-b4-tsync-9d29944741e7

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

