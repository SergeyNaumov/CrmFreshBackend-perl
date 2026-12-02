# gigachat.pm

package gigachat;

use strict;
use warnings;
use utf8;
use JSON qw(encode_json decode_json to_json from_json);
use Time::HiRes qw(time);
use Encode qw(encode_utf8 decode_utf8);
use open ':std', ':encoding(UTF-8)';
use Data::Dumper;
# === Настройки (замените на свои значения) ===
my $CLIENT_ID = '0199dc8b-61f8-7df7-99c6-f5f32fbd93f7';
my $BASIC_AUTH = 'MDE5OWRjOGItNjFmOC03ZGY3LTk5YzYtZjVmMzJmYmQ5M2Y3OjIyMDU5OTFhLWVjNTUtNDY2ZS05ODU5LWY0Zjc2YTVjNTcyNg==';

# === Глобальные переменные для токена ===
my ($ACCESS_TOKEN, $TOKEN_TS);

# === ВКЛЮЧИТЬ/ВЫКЛЮЧИТЬ ОТЛАДКУ ===
my $DEBUG = 0;  # ← поставьте 1 для вывода curl-команд, 0 — чтобы отключить

# === Внутренняя функция: выполнить curl с логированием ===
sub _run_curl {
    my ($url, %opts) = @_;

    my @cmd = ('curl', '-k', '--silent', '--show-error', '--fail-with-body');
    push @cmd, '--connect-timeout', '10';
    push @cmd, '--max-time', '30';

    if (my $headers = $opts{headers}) {
        for my $h (@$headers) {
            push @cmd, '-H', $h;
        }
    }

    if (defined $opts{data}) {
        push @cmd, '-d', $opts{data};
    }

    if ($opts{json}) {
        my $json_str = encode_json($opts{json});
        push @cmd, '-H', 'Content-Type: application/json; charset=utf-8';
        push @cmd, '--data-raw', $json_str;
    }

    push @cmd, $url;

    # === ВЫВОД КОМАНДЫ ДЛЯ ОТЛАДКИ ===
    if ($DEBUG) {
        # Экранируем аргументы для безопасного копирования в терминал
        my @escaped = map {
            s/(['"\\])/\\$1/g;
            "'$_'";
        } @cmd;
        warn "Выполняется команда:\n  " . join(' ', @escaped) . "\n\n";
    }

    # Запускаем curl
    my $pid = open(my $fh, '-|', @cmd);
    unless ($pid) {
        return (500, "Не удалось запустить curl: $!");
    }

    my $content = do { local $/; <$fh> };
    close $fh;
    my $exit_code = $? >> 8;

    # Определяем HTTP-статус по коду curl
    my $http_code = 200;
    if ($exit_code != 0) {
        # curl возвращает 22 при HTTP 4xx/5xx с --fail-with-body
        $http_code = ($exit_code == 22) ? 500 : 500;
        # Но мы не знаем точный код — можно попробовать извлечь из тела, но проще логировать
    }

    return ($http_code, $content);
}

# === Получить токен (без зацикливания) ===
sub _get_token {
    my $now = time();
    if ($ACCESS_TOKEN && $TOKEN_TS + 540 > $now) {
        return 1;
    }

    my $cmd = sprintf(
        q{curl -k -s -f -X POST } .
        q{-H 'Authorization: Basic %s' } .
        q{-H 'RqUID: %s' } .
        q{-H 'Content-Type: application/x-www-form-urlencoded' } .
        q{--data 'scope=GIGACHAT_API_PERS&grant_type=client_credentials' } .
        q{'https://ngw.devices.sberbank.ru:9443/api/v2/oauth'},
        $BASIC_AUTH, $CLIENT_ID
    );

    my $out = `$cmd 2>/dev/null`;
    if ($? == 0) {
        my $data = eval { decode_json($out) };
        if ($data && $data->{access_token}) {
            $ACCESS_TOKEN = $data->{access_token};
            $TOKEN_TS = time();
            return 1;
        }
    }
    return 0;
}

# === Основная функция: prompt($строка) → ($ответ, $ошибка) ===
# === Основная функция ===
sub prompt {
    my ($text) = @_;

    # === НОРМАЛИЗАЦИЯ ВХОДНОЙ СТРОКИ ===
    #unless (defined $text) {
    #    return ('', 'empty input');
    #}
    Encode::_utf8_on($text);




    # === Получение токена ===
    unless (_get_token()) {
        return ('', 'token error');
    }

    # === Формирование запроса ===
    my $json_struct = {
        model              => 'GigaChat:latest',
        messages           => [{ role => 'user', content => $text }],
        temperature        => 0.7,
        max_tokens         => 255,
        n                  => 1,
        repetition_penalty => 1.0
    };
    use Data::Dumper;


    my $json_text = to_json($json_struct);
    #print "json_text: ".$json_text;
    #return '';
    my $json_bytes = encode_utf8($json_text);
    $json_bytes =~ s/'/'\\''/g;

    my $cmd = sprintf(
        q{curl -k -s -f -X POST } .
        q{-H 'Authorization: Bearer %s' } .
        q{-H 'Content-Type: application/json; charset=utf-8' } .
        q{--data-raw '%s' } .
        q{'https://gigachat.devices.sberbank.ru/api/v1/chat/completions'},
        $ACCESS_TOKEN, $json_bytes
    );

    if ($DEBUG) {
        warn "[DEBUG] Отправляется JSON:\n$json_text\n\n";
    }

    my $out = `$cmd 2>/dev/null`;

    if ($? == 0) {
        my $data = eval { from_json($out) };
        #print Dumper({data=>$data});
        if ($data && ref($data->{choices}) eq 'ARRAY' && @{$data->{choices}}) {
            my $content = $data->{choices}[0]{message}{content} // '';
            return $content;
        }
    }

    return ('', 'request failed');
}


1;