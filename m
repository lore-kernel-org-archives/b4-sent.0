From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:57:07 +0200
Subject: [PATCH] misc: fastrpc: don't leave a freed buffer on fl->mmaps in
 fastrpc_req_mmap()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-18-v1-1-563cee266da7@akamai.com>
X-B4-Tracking: v=1; b=H4sIACKuM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQwtdw5TkpCQzi8RkUzMzJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAG4fFcZoAAAA
X-Change-ID: 20261228-p-18-1dcbb68ac566
To: Srinivas Kandagatla <srini@kernel.org>, 
 Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, Arnd Bergmann <arnd@arndb.de>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jianping Li <jianping.li@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549026; l=2739;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=6E6Uv8pLofqXhmPQJJ/qq3XYzBJTXJT9CnwetpabC4s=;
 b=AHIVPwTF1Cs7OSHyXSVVxVKfvCRJL0P0vFvvBneWKPGkB6Fm4bmYppRKtdRRGa3Q5JwdfVPul
 erpiMzbINfXCRM9J6Wdah0K6ZjF2mJ+8AWh+Weu4ry5DiZeqweNS58r
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fastrpc_req_mmap() adds the new buffer to fl->mmaps before it copies the
result back to user space. If copy_to_user() fails, the err_assign path
calls fastrpc_req_munmap_impl(), which unmaps and frees the buffer.

Commit 6102ceb4eab8 ("misc: fastrpc: Remove buffer from list prior to
unmap operation") moved the list_del() out of fastrpc_req_munmap_impl()
and into fastrpc_req_munmap(), but did not update this second caller.
Since then the error path frees the buffer while it is still on
fl->mmaps, so a later FASTRPC_IOCTL_MUNMAP walks freed memory and
fastrpc_user_free() frees the buffer a second time on release.

Only add the buffer to fl->mmaps once copy_to_user() has succeeded, so
no other thread can find it before it is fully set up, and do the debug
print before that. If the unmap in the error path fails, the buffer is
still mapped on the DSP, so put it on fl->mmaps to be freed on release,
as fastrpc_req_munmap() does.

Found with an AI-assisted code review (Claude Code).
Compile-tested only (x86_64, COMPILE_TEST); not tested on hardware with
a FastRPC DSP.

Fixes: 6102ceb4eab8 ("misc: fastrpc: Remove buffer from list prior to unmap operation")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/misc/fastrpc.c | 15 ++++++++++-----
 1 file changed, 10 insertions(+), 5 deletions(-)

diff --git a/drivers/misc/fastrpc.c b/drivers/misc/fastrpc.c
index 717856b602e2..1ed841b03850 100644
--- a/drivers/misc/fastrpc.c
+++ b/drivers/misc/fastrpc.c
@@ -2245,10 +2245,6 @@ static int fastrpc_req_mmap(struct fastrpc_user *fl, char __user *argp)
 	/* let the client know the address to use */
 	req.vaddrout = rsp_msg.vaddr;
 
-	spin_lock(&fl->lock);
-	list_add_tail(&buf->node, &fl->mmaps);
-	spin_unlock(&fl->lock);
-
 	if (copy_to_user((void __user *)argp, &req, sizeof(req))) {
 		err = -EFAULT;
 		goto err_assign;
@@ -2257,10 +2253,19 @@ static int fastrpc_req_mmap(struct fastrpc_user *fl, char __user *argp)
 	dev_dbg(dev, "mmap\t\tpt 0x%09lx OK [len 0x%08llx]\n",
 		buf->raddr, buf->size);
 
+	spin_lock(&fl->lock);
+	list_add_tail(&buf->node, &fl->mmaps);
+	spin_unlock(&fl->lock);
+
 	return 0;
 
 err_assign:
-	fastrpc_req_munmap_impl(fl, buf);
+	if (fastrpc_req_munmap_impl(fl, buf)) {
+		/* still mapped on the DSP: free it on release */
+		spin_lock(&fl->lock);
+		list_add_tail(&buf->node, &fl->mmaps);
+		spin_unlock(&fl->lock);
+	}
 
 	return err;
 }

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-18-1dcbb68ac566

Best regards,
--  
Shahak Morag <smorag@akamai.com>

