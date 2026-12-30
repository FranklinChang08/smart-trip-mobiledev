@props([
    'initialData' => [],
    'title' => 'Link Website (Opsional)',
    'accent' => 'primary',
])

@php
    $isOrange = $accent === 'orange' || $accent === '#934515';
    $barClass = $isOrange ? 'bg-[#934515]' : 'bg-primary';
    $btnClass = $isOrange ? 'bg-[#934515] hover:bg-[#7D3A11]' : 'bg-primary hover:bg-[#00524B]';
    $ringClass = $isOrange ? 'focus:ring-[#934515]' : 'focus:ring-primary';

    $oldLinks = old('link_websites', null);
    $rows = [];

    if (is_array($oldLinks)) {
        foreach ($oldLinks as $item) {
            if (!is_array($item)) {
                continue;
            }
            $rows[] = [
                'url_from' => (string) ($item['url_from'] ?? ''),
                'link_url' => (string) ($item['link_url'] ?? ''),
            ];
        }
    } else {
        foreach ($initialData as $item) {
            $urlFrom = is_array($item) ? ($item['url_from'] ?? '') : ($item->url_from ?? '');
            $linkUrl = is_array($item) ? ($item['link_url'] ?? '') : ($item->link_url ?? '');
            $rows[] = [
                'url_from' => (string) $urlFrom,
                'link_url' => (string) $linkUrl,
            ];
        }
    }

    $maxLinks = 5;
    if (count($rows) > $maxLinks) {
        $rows = array_slice($rows, 0, $maxLinks);
    }

    if (empty($rows)) {
        $rows[] = ['url_from' => '', 'link_url' => ''];
    }
@endphp

<div class="bg-white p-6 rounded-xl border border-border shadow-sm space-y-4" data-link-website-wrapper>
    <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 border-b border-border pb-3">
        <div>
            <h2 class="text-base font-bold text-textPrimary flex items-center gap-2">
                <span class="w-2 h-5 {{ $barClass }} rounded-full"></span>
                <span>{{ $title }}</span>
                <span id="link-website-counter"
                    class="px-2 py-0.5 text-[11px] font-semibold rounded-full bg-slate-100 text-textSecondary border border-border">
                    {{ count($rows) }}/{{ $maxLinks }}
                </span>
            </h2>
            <p class="text-xs text-textSecondary mt-0.5">
                Tambahkan tautan website resmi, media sosial, atau portal informasi terkait jika tersedia (maksimal {{ $maxLinks }} link).
            </p>
        </div>

        <button type="button" id="btn-add-link-website"
            class="inline-flex items-center justify-center gap-1.5 px-3.5 py-2 {{ $btnClass }} text-white text-xs font-semibold rounded-lg transition shadow-sm shrink-0 cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed">
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4"></path>
            </svg>
            <span id="btn-add-link-website-label">Tambah Link</span>
        </button>
    </div>

    @error('link_websites')
        <p class="text-xs text-red-600 font-medium" role="alert">{{ $message }}</p>
    @enderror

    <div id="link-website-rows" class="space-y-3" data-next-index="{{ count($rows) }}">
        @foreach ($rows as $idx => $row)
            @php
                $hasUrlFromErr = $errors->has("link_websites.$idx.url_from");
                $hasLinkUrlErr = $errors->has("link_websites.$idx.link_url");
            @endphp
            <div class="link-website-row grid grid-cols-1 md:grid-cols-12 gap-3 items-start p-3.5 rounded-xl bg-slate-50/70 border border-border">
                <div class="md:col-span-4">
                    <label class="block text-xs font-semibold text-textPrimary mb-1">
                        Sumber / Platform
                    </label>
                    <input type="text"
                        name="link_websites[{{ $idx }}][url_from]"
                        value="{{ $row['url_from'] }}"
                        placeholder="Contoh: Website Resmi, Instagram, Traveloka"
                        @class([
                            "w-full px-3 py-2 bg-white border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 $ringClass transition-all",
                            'border-red-500 ring-1 ring-red-500/20' => $hasUrlFromErr,
                            'border-border' => !$hasUrlFromErr,
                        ])>
                    @if ($hasUrlFromErr)
                        <p class="text-xs text-red-600 mt-1 font-medium" role="alert">
                            {{ $errors->first("link_websites.$idx.url_from") }}
                        </p>
                    @endif
                </div>

                <div class="md:col-span-7">
                    <label class="block text-xs font-semibold text-textPrimary mb-1">
                        URL Website
                    </label>
                    <input type="url"
                        name="link_websites[{{ $idx }}][link_url]"
                        value="{{ $row['link_url'] }}"
                        placeholder="https://contoh-website.com"
                        @class([
                            "w-full px-3 py-2 bg-white border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 $ringClass transition-all",
                            'border-red-500 ring-1 ring-red-500/20' => $hasLinkUrlErr,
                            'border-border' => !$hasLinkUrlErr,
                        ])>
                    @if ($hasLinkUrlErr)
                        <p class="text-xs text-red-600 mt-1 font-medium" role="alert">
                            {{ $errors->first("link_websites.$idx.link_url") }}
                        </p>
                    @endif
                </div>

                <div class="md:col-span-1 flex md:justify-end md:pt-6">
                    <button type="button"
                        class="btn-remove-link-website inline-flex items-center justify-center gap-1 px-2.5 py-2 rounded-lg border border-red-200 bg-red-50 text-red-600 hover:bg-red-100 text-xs font-semibold transition cursor-pointer"
                        title="Hapus baris link">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16">
                            </path>
                        </svg>
                        <span class="md:hidden">Hapus</span>
                    </button>
                </div>
            </div>
        @endforeach
    </div>

    <template id="link-website-row-template">
        <div class="link-website-row grid grid-cols-1 md:grid-cols-12 gap-3 items-start p-3.5 rounded-xl bg-slate-50/70 border border-border">
            <div class="md:col-span-4">
                <label class="block text-xs font-semibold text-textPrimary mb-1">
                    Sumber / Platform
                </label>
                <input type="text"
                    name="link_websites[__INDEX__][url_from]"
                    placeholder="Contoh: Website Resmi, Instagram, Traveloka"
                    class="w-full px-3 py-2 bg-white border border-border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 {{ $ringClass }} transition-all">
            </div>

            <div class="md:col-span-7">
                <label class="block text-xs font-semibold text-textPrimary mb-1">
                    URL Website
                </label>
                <input type="url"
                    name="link_websites[__INDEX__][link_url]"
                    placeholder="https://contoh-website.com"
                    class="w-full px-3 py-2 bg-white border border-border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 {{ $ringClass }} transition-all">
            </div>

            <div class="md:col-span-1 flex md:justify-end md:pt-6">
                <button type="button"
                    class="btn-remove-link-website inline-flex items-center justify-center gap-1 px-2.5 py-2 rounded-lg border border-red-200 bg-red-50 text-red-600 hover:bg-red-100 text-xs font-semibold transition cursor-pointer"
                    title="Hapus baris link">
                    <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                            d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16">
                        </path>
                    </svg>
                    <span class="md:hidden">Hapus</span>
                </button>
            </div>
        </div>
    </template>
</div>

<script>
    document.addEventListener('DOMContentLoaded', function () {
        const MAX_LINKS = {{ $maxLinks }};
        const rowsContainer = document.getElementById('link-website-rows');
        const addBtn = document.getElementById('btn-add-link-website');
        const addBtnLabel = document.getElementById('btn-add-link-website-label');
        const counterEl = document.getElementById('link-website-counter');
        const tpl = document.getElementById('link-website-row-template');
        if (!rowsContainer || !addBtn || !tpl) return;

        let nextIndex = parseInt(rowsContainer.dataset.nextIndex || '1', 10);

        function updateLinkLimitState() {
            const count = rowsContainer.querySelectorAll('.link-website-row').length;
            const isFull = count >= MAX_LINKS;

            addBtn.disabled = isFull;
            if (addBtnLabel) {
                addBtnLabel.textContent = isFull ? `Maksimal ${MAX_LINKS} Link` : 'Tambah Link';
            }
            if (counterEl) {
                counterEl.textContent = `${count}/${MAX_LINKS}`;
            }
        }

        function appendRow() {
            const currentCount = rowsContainer.querySelectorAll('.link-website-row').length;
            if (currentCount >= MAX_LINKS) {
                updateLinkLimitState();
                return;
            }

            const html = tpl.innerHTML.replace(/__INDEX__/g, String(nextIndex++));
            const temp = document.createElement('div');
            temp.innerHTML = html.trim();
            const row = temp.firstElementChild;
            if (row) {
                rowsContainer.appendChild(row);
            }
            updateLinkLimitState();
        }

        addBtn.addEventListener('click', appendRow);

        rowsContainer.addEventListener('click', function (e) {
            const removeBtn = e.target.closest('.btn-remove-link-website');
            if (!removeBtn) return;

            const row = removeBtn.closest('.link-website-row');
            if (!row) return;

            const allRows = rowsContainer.querySelectorAll('.link-website-row');
            if (allRows.length <= 1) {
                row.querySelectorAll('input').forEach(inp => {
                    inp.value = '';
                });
                updateLinkLimitState();
                return;
            }

            row.remove();
            updateLinkLimitState();
        });

        updateLinkLimitState();
    });
</script>
