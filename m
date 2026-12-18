From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Fri, 18 Dec 2026 12:52:18 +0100
Subject: [PATCH] misc: fastrpc: Do not let userspace request a privileged
 process
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-fastrpc-privileged-v1-1-6e57a7b9b221@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAHEeJWsC/x3MQQqAIBBA0avErBtIK4uuEi2sxhqIkjEkkO6et
 HyL/xMEEqYAQ5FAKHLg68xQZQHLbs+NkNds0JU2SiuDc4POhlv8gl448kEbrdg5qvu+NdrMNeT
 WCzl+/u84ve8HvWAsimcAAAA=
X-Change-ID: 20261216-b4-fastrpc-privileged-7fe3885626b3
To: Srinivas Kandagatla <srini@kernel.org>, 
 Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, Arnd Bergmann <arnd@arndb.de>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Thierry Escande <thierry.escande@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797594738; l=2250;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=XIXhVZa3IGOxRuZBJlnnYYzU6FHUIfDRT3RVrQimxsk=;
 b=U6sf8GmKS8txad5KtBtKWgXT5b/2uRm07lfLz4T5WeMnUkKjrTzUMNaW0+XHofPv5YoNBCYAq
 UQ3kQTHPdrPCgZAbTPpsw9mS53Qa+MdEHJxR/bTIrc+IYjjVqPEP35L
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When userspace creates a process on the DSP with
FASTRPC_IOCTL_INIT_CREATE, the driver copies the attribute flags from
the request and sends them to the DSP unchanged.

One of these flags is FASTRPC_MODE_PRIVILEGED. It marks the new process
as privileged, and the DSP firmware gives such a process more rights
than a normal one. Because the driver does not check the flags, any
user who can open the fastrpc device can ask for a privileged process.

The flag is meant to be set by the kernel. Qualcomm's userspace library
(github.com/qualcomm/fastrpc) never sets it and notes next to it that
the attribute "will be populated in kernel". This driver has no policy
for it, so clear it on every request.

No current user is affected. The library does not set the flag, and
hexagonrpcd passes 0 in the attributes. The change only clears the flag
and does not refuse any request, unlike commit bab2f5e8fd5d ("misc:
fastrpc: Restrict untrusted app to attach to privileged PD"), which was
reverted because it broke hexagonrpcd.

The same problem was raised in the review of the accel/qda driver.

Link: https://lore.kernel.org/all/ee38ceff-cd30-4e9a-aa22-79fd5e5463cb@oss.qualcomm.com/
Fixes: d73f71c7c6ee ("misc: fastrpc: Add support for create remote init process")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
 drivers/misc/fastrpc.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/misc/fastrpc.c b/drivers/misc/fastrpc.c
index ca5af64f393155dade934aaf410571e2ccc76d6e..c8e942974459d369432ead12fd1fd23f4d176615 100644
--- a/drivers/misc/fastrpc.c
+++ b/drivers/misc/fastrpc.c
@@ -1692,6 +1692,12 @@ static int fastrpc_init_create_process(struct fastrpc_user *fl,
 		goto err;
 	}
 
+	/*
+	 * FASTRPC_MODE_PRIVILEGED must be set by the kernel, not by the
+	 * caller. The driver has no policy to grant it, so always clear it.
+	 */
+	init.attrs &= ~FASTRPC_MODE_PRIVILEGED;
+
 	if (init.attrs & FASTRPC_MODE_UNSIGNED_MODULE)
 		unsigned_module = true;
 

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261216-b4-fastrpc-privileged-7fe3885626b3

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

