<?php

namespace App\Http\Controllers\Admin\Concerns;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

trait HandlesLinkWebsites
{
    /**
     * Aturan validasi untuk input dinamis link_websites.
     */
    protected function linkWebsiteValidationRules(): array
    {
        return [
            'link_websites' => ['nullable', 'array', 'max:5'],
            'link_websites.*' => ['nullable', 'array:url_from,link_url'],
            'link_websites.*.url_from' => [
                'nullable',
                'string',
                'max:100',
                'required_with:link_websites.*.link_url',
            ],
            'link_websites.*.link_url' => [
                'nullable',
                'url',
                'max:2048',
                'required_with:link_websites.*.url_from',
            ],
        ];
    }

    /**
     * Pesan error validasi untuk input dinamis link_websites.
     */
    protected function linkWebsiteValidationMessages(): array
    {
        return [
            'link_websites.max' => 'Maksimal 5 link website yang dapat ditambahkan.',
            'link_websites.*.url_from.required_with' => 'Sumber atau nama platform link wajib diisi jika URL diisi.',
            'link_websites.*.url_from.max' => 'Sumber link maksimal 100 karakter.',
            'link_websites.*.link_url.required_with' => 'URL website wajib diisi jika sumber link diisi.',
            'link_websites.*.link_url.url' => 'Format URL link website tidak valid (awali dengan http:// atau https://).',
            'link_websites.*.link_url.max' => 'URL link website maksimal 2048 karakter.',
        ];
    }

    /**
     * Menyimpan atau menyinkronkan relasi polimorfik link_website untuk model destinasi/lokasi.
     */
    protected function syncLinkWebsites(Model $model, array $rawLinks): void
    {
        $model->linkWebsites()->delete();

        $savedCount = 0;
        foreach ($rawLinks as $entry) {
            if ($savedCount >= 5) {
                break;
            }
            if (!is_array($entry)) {
                continue;
            }

            $urlFrom = trim((string) ($entry['url_from'] ?? ''));
            $linkUrl = trim((string) ($entry['link_url'] ?? ''));

            if ($urlFrom === '' || $linkUrl === '') {
                continue;
            }

            $model->linkWebsites()->create([
                'id_link' => (string) Str::uuid(),
                'url_from' => $urlFrom,
                'link_url' => $linkUrl,
            ]);
            $savedCount++;
        }
    }
}
