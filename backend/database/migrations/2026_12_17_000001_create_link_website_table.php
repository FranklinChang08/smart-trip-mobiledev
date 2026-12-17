<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        if (!Schema::hasTable('link_website')) {
            Schema::create('link_website', function (Blueprint $table) {
                $table->uuid('id_link')->primary();
                $table->uuidMorphs('destinasi');
                $table->string('url_from', 100);
                $table->text('link_url');
                $table->timestamps();
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('link_website');
    }
};
