From: Christopher Lusk <clusk@northecho.dev>
Date: Thu, 17 Dec 2026 08:34:58 -0500
Subject: [PATCH v6 4/4] iomap: don't stop zeroing for a fatal signal unless
 requested
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ext4-eintr-v6-4-f54730d2cbb5@northecho.dev>
References: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
In-Reply-To: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, Jonathan Corbet <corbet@lwn.net>, 
 linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>, Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514504; l=1400;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=/zGHP0lfsQZvo9Ko45H9a1zVcxL/9ZkHSwz/zbdudo4=;
 b=Tt6YToQgHuEa5AIQreYNgp+URND+dO1/nWVcIjVidSgeUWdjEPOI8m6pOC6U+ADS6UiJrdoWv
 42eYumANiByC/sga36oSeDj962fTLohZ06tjH9U8ag41fUC0MrXvvEx
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iomap_write_begin() returns -EINTR when a fatal signal is pending.
Commit d1908f52557b ("fs: break out of iomap_file_buffered_write on
fatal signals") added this for large buffered writes, but it also
stops zeroing.

With buffered_iomap, an ext4 truncate-down zeroes the EOF block after
recording the new size, and the -EINTR is reported through
ext4_std_error(), which can remount the filesystem read-only.

Only stop when IOMAP_KILLABLE is set. Zeroing that doesn't pass it,
including all XFS zeroing, no longer stops for a fatal signal.

Found by LLM-driven ext4 concurrency testing.

Suggested-by: Christoph Hellwig <hch@infradead.org>
Fixes: 68738d77ce86 ("ext4: implement partial block zero range path using iomap")
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
Reviewed-by: Christoph Hellwig <hch@lst.de>
---
 fs/iomap/buffered-io.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index c736777d7ce2..203d11f3ffb9 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1045,7 +1045,7 @@ static int iomap_write_begin(struct iomap_iter *iter,
 	*foliop = NULL;
 	*plen = 0;
 
-	if (fatal_signal_pending(current))
+	if ((iter->flags & IOMAP_KILLABLE) && fatal_signal_pending(current))
 		return -EINTR;
 
 	folio = __iomap_get_folio(iter, write_ops, len);

-- 
2.56.1

