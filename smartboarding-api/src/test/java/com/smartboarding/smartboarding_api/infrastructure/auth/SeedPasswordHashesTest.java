package com.smartboarding.smartboarding_api.infrastructure.auth;

import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.regex.Pattern;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Os hashes do seed precisam bater com o pepper público de dev. Confere contra a
 * constante, não contra a variável de ambiente (que o Surefire sobrescreve).
 */
class SeedPasswordHashesTest {

    private static final Pattern HASH = Pattern.compile("\\$argon2id\\$[^']+");
    private static final String HASH_COMPARTILHADO_DA_V2 =
            "$argon2id$v=19$m=16384,t=2,p=1$Dbh9QDoCbk5sXcTCOMEN7g$";

    private static String ler(String arquivo) throws IOException {
        return new ClassPathResource("db/seed/" + arquivo).getContentAsString(StandardCharsets.UTF_8);
    }

    private static List<String> hashesNovos(String sql) {
        // Na V8 cada UPDATE traz primeiro o hash novo (SET) e depois o antigo (WHERE).
        return sql.lines()
                .filter(l -> l.startsWith("UPDATE"))
                .map(l -> HASH.matcher(l).results().findFirst().orElseThrow().group())
                .toList();
    }

    @Test
    void seedLogaComPepperDeDev() throws IOException {
        var encoder = new PepperedPasswordEncoder(DevPasswordPepper.VALUE);
        List<String> novos = hashesNovos(ler("V8__seed_dev_pepper.sql"));

        assertThat(novos).hasSize(2);
        assertThat(encoder.matches("sb@2026", novos.get(0))).isTrue();
        assertThat(encoder.matches("sb@2026@123", novos.get(1))).isTrue();
    }

    /** A V8 troca pelo hash antigo no WHERE: a V2 não pode ter mudado. */
    @Test
    void v2ContinuaIntacta() throws IOException {
        assertThat(ler("V2__seed_data.sql")).contains(HASH_COMPARTILHADO_DA_V2);
    }
}
