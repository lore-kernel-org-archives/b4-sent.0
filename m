From: Thomas Roos <thomas@roosesweb.de>
Date: Thu, 24 Dec 2026 00:34:40 +0100
Subject: [meta-virtualization][PATCH 3/3] crun: add PACKAGECONFIG for krun
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-libkrun-v1-3-ff5e7eb5fb6d@roosesweb.de>
References: <20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de>
In-Reply-To: <20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de>
To: meta-virtualization@lists.yoctoproject.org
Cc: bruce.ashfield@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798068878; l=1145;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=6KBOcn1CR9tu9QLIXezEE27dUwXEozqdlONm5IST8zk=;
 b=KrAunBBieac9/ErQICbo5IdPL6mn9scNfnqUxWqkiHuWqftgappBat5HOUa9y+ygP7o1knX8i
 65zg5k8cgf4CYITsGKXyWT7tsjJrozigSKIzOR89eULf2ajGgoXG7aI
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With krun, crun can run a container in a small virtual machine with its own
kernel, for example with podman run --runtime krun. It is off by default.

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 recipes-containers/crun/crun_git.bb | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/recipes-containers/crun/crun_git.bb b/recipes-containers/crun/crun_git.bb
index dfb82e7a..942ca092 100644
--- a/recipes-containers/crun/crun_git.bb
+++ b/recipes-containers/crun/crun_git.bb
@@ -43,6 +43,9 @@ PACKAGECONFIG ??= " \
 
 PACKAGECONFIG[caps] = "--enable-caps,--disable-caps,libcap"
 PACKAGECONFIG[external-yajl] = "--disable-embedded-yajl,--enable-embedded-yajl,yajl"
+# run containers as virtual machines, when crun is called as krun or with the
+# annotation run.oci.handler=krun
+PACKAGECONFIG[krun] = "--with-libkrun,--without-libkrun,libkrun,libkrun"
 # whether to regenerate manpages that are already present in the repo
 PACKAGECONFIG[man] = ",,go-md2man-native"
 PACKAGECONFIG[seccomp] = "--enable-seccomp,--disable-seccomp,libseccomp"

-- 
2.56.1

