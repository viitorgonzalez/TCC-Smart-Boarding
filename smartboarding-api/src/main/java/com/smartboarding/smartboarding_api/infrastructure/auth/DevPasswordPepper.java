package com.smartboarding.smartboarding_api.infrastructure.auth;

import java.util.Arrays;
import java.util.Set;

/**
 * Pepper PÚBLICO de dev/teste: o mesmo que o pom.xml entrega ao Surefire e que
 * gerou os hashes do seed (db/seed/V8). Publicado de propósito, para o seed e o
 * e2e funcionarem sem segredo versionado.
 *
 * <p>Esta constante NUNCA é valor padrão do pepper: a API lê o pepper só do
 * PASSWORD_PEPPER. Ela serve apenas para a trava abaixo reconhecer o valor e
 * para os testes.
 */
public final class DevPasswordPepper {

    public static final String VALUE = "unit-teste-pepper-fixo-de-32-caracteres-no-minimo";

    private DevPasswordPepper() {
    }

    private static final Set<String> ALLOWED_PROFILES = Set.of("local", "dev", "test");

    /**
     * Com o pepper de dev, todo perfil ativo precisa estar na lista de
     * permissão, e ao menos um precisa estar ativo: {@code prod,dev} é
     * recusado, porque basta o {@code prod} presente. Qualquer outro pepper
     * passa direto.
     */
    public static void assertAllowed(String pepper, String[] activeProfiles) {
        if (!VALUE.equals(pepper)) {
            return;
        }
        boolean allowed = activeProfiles.length > 0
                && Arrays.stream(activeProfiles).allMatch(ALLOWED_PROFILES::contains);
        if (!allowed) {
            throw new IllegalStateException(
                    "O pepper público de dev/teste só vale com os perfis local, dev ou test (ativos: "
                            + String.join(",", activeProfiles) + ")");
        }
    }
}
