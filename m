From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Subject: [PATCH RESEND 0/4] tools/mm/page_owner_sort: fix memory handling
 bugs
Date: Sat, 02 Jan 2027 14:36:56 +0300
Message-Id: <20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFjhOGsC/yWMOw7CQAwFrxK5xtJ6QYlETVoKKBFFErxgit3ID
 h8pyt0xUM48zZvBWIUNttUMyk8xKdmBVhUMty5fGeXiDDHEJlCI2G9w7FyXV2ZFKzphkjcbEqe
 GUk1rqiN4Pir/Bq9PcGiP7X4H57+3R3/nYfr+wrJ8ALksy4+EAAAA
X-Change-ID: 20270102-b4-page-owner-sort-fixes-1ef71f613162
To: vbabka@kernel.org, hannes@cmpxchg.org, akpm@linux-foundation.org, 
 david@kernel.org
Cc: surenb@google.com, mhocko@suse.com, brendan.jackman@linux.dev, 
 ziy@nvidia.com, liam@infradead.org, rppt@kernel.org, aquini@redhat.com, 
 audra@redhat.com, caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, 
 Emir Faruk Topal <topalemirfaruk1@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798889817; l=1354;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=5jUDTqM8TRJKlD2+jUR87AfGgV9whACchmStSmdnV1E=;
 b=0Ks+kSSxUijc/2VbKsJTjHNWLOrtv62MNgPccVgChPtBKyvGCtyn3wwiJuq/VU+MkVq0PdPTd
 4YA/BaM9zI6CyPxWYE3WbwVxfYq8YXNDAdIkG9UD44HY7YvObFF8qyG
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series contains four fixes for tools/mm/page_owner_sort.c found
with AddressSanitizer: an out-of-bounds read of non-terminated record
text, an overlapping copy when stripping timestamps, a read before the
start of a record in get_allocator(), and the use of stale or
uninitialized data from ext_buf.

I am resending these patches as plain text because my mail client
damaged the whitespace in the previous posting, which made the patches
impossible to apply. The code is unchanged. Please disregard the
previous posting.

Previous posting:
https://lore.kernel.org/all/CAPRA58a1AfmwBwGMWMVSaa1bG+EzUx_QgifXTMgOuK=mJEf-JQ@mail.gmail.com/

Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
---
Emir Faruk Topal (4):
      tools/mm/page_owner_sort: NUL-terminate record text before remove_pattern()
      tools/mm/page_owner_sort: use memmove() to strip the timestamp
      tools/mm/page_owner_sort: avoid reading before the record in get_allocator()
      tools/mm/page_owner_sort: reset the PFN line before reading each record

 tools/mm/page_owner_sort.c | 17 ++++++++++++-----
 1 file changed, 12 insertions(+), 5 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-b4-page-owner-sort-fixes-1ef71f613162

Best regards,
--  
Emir Faruk Topal <topalemirfaruk1@gmail.com>

