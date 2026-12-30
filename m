From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 15:02:37 -0600
Subject: [PATCH] smb: client: fix iface refcount leak in
 parse_server_interfaces()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l1419-v1-1-d8c1cbcc037a@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAGxxNWsC/yXMQQ5AMBBA0avIrDXplDTlKmKhDAZBWkQi7q5Yv
 sX/F3hyTB7y6AJHB3te5gCMI6j7au5IcBMMSiqNKpFitHsnJkwxE0ZqS5Vq0RgNIVgdtXx+s6L
 87Xc7UL29B7jvB2c42kZuAAAA
X-Change-ID: 20261230-kbug-l1419-806bea2f1886
To: Paulo Alcantara <pc@manguebit.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Ronnie Sahlberg <ronniesahlberg@gmail.com>, 
 Shyam Prasad N <sprasad@microsoft.com>, Tom Talpey <tom@talpey.com>, 
 Bharath SM <bharathsm@microsoft.com>, Steve French <stfrench@microsoft.com>, 
 linux-cifs@vger.kernel.org, samba-technical@lists.samba.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798664556; l=1519;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=xGGw98GJsV3vG6IQJb78piok0W3QEopLewHC8xUe6gg=;
 b=wYS7ZWvsv6g7bqaJLv08TnkdrmPsDK15Q+vyFoM7f9PiWUBSDWTH+XFjZ+ZmYlC1PEmIZlt1L
 k6gW7C5hEU7Aw/Wa3OeCxU2WdzcpgY8h1ZJgg2BAV+Z+o+6yUgvTpVM
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

parse_server_interfaces() takes a reference on the first slower
interface to use it as the insertion point for a new entry, but when
allocating the new entry fails it jumps to out without dropping that
reference, leaking the interface. Drop it on the allocation failure
path as the success path does.

Found by a static analysis tool.

Fixes: aa45dadd34e4 ("cifs: change iface_list from array to sorted linked list")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/smb/client/smb2ops.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/smb/client/smb2ops.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/fs/smb/client/smb2ops.c b/fs/smb/client/smb2ops.c
index 54f6d5433653..4d0db0d29985 100644
--- a/fs/smb/client/smb2ops.c
+++ b/fs/smb/client/smb2ops.c
@@ -772,6 +772,8 @@ parse_server_interfaces(struct network_interface_info_ioctl_rsp *buf,
 		/* no match. insert the entry in the list */
 		info = kmalloc_obj(struct cifs_server_iface);
 		if (!info) {
+			if (!list_entry_is_head(iface, &ses->iface_list, iface_head))
+				kref_put(&iface->refcount, release_iface);
 			rc = -ENOMEM;
 			goto out;
 		}

---
base-commit: 19a5241d15ae20c422520e241d77c6bf4ce1f675
change-id: 20261230-kbug-l1419-806bea2f1886

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

