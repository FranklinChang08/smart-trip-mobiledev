<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class LinkWebsite extends Model
{
    use HasFactory, HasUuids;

    protected $table = 'link_website';
    protected $primaryKey = 'id_link';

    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id_link',
        'destinasi_id',
        'destinasi_type',
        'url_from',
        'link_url',
    ];

    public function destinasi(): MorphTo
    {
        return $this->morphTo();
    }

}
