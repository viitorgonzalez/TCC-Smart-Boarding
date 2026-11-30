package com.smartboarding.smartboarding_api.infrastructure.auth;

import com.smartboarding.smartboarding_api.infrastructure.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.mock.env.MockEnvironment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * O pepper público de dev/teste só pode valer nos perfis local, dev e test.
 * Fora deles a API recusa subir (fail fast no boot).
 */
class DevPasswordPepperTest {

    private static final String DEV = DevPasswordPepper.VALUE;
    private static final String PEPPER_REAL = "pepper-real-gerado-com-openssl-rand-hex-32-aaaa";

    @ParameterizedTest
    @ValueSource(strings = {"local", "dev", "test", "local,dev"})
    void aceitaComLocalDevOuTest(String perfis) {
        assertThatCode(() -> DevPasswordPepper.assertAllowed(DEV, perfis.split(",")))
                .doesNotThrowAnyException();
    }

    @Test
    void recusaComProd() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"prod"}))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("local, dev ou test");
    }

    @Test
    void recusaComOutroPerfil() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"staging"}))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void recusaSemPerfil() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{}))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void recusaComProdMesmoJuntoDeDev() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"prod", "dev"}))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void pepperRealSobeEmProd() {
        assertThatCode(() -> DevPasswordPepper.assertAllowed(PEPPER_REAL, new String[]{"prod"}))
                .doesNotThrowAnyException();
    }

    @Test
    void beanRecusaPepperDeDevEmProd() {
        var env = new MockEnvironment();
        env.setActiveProfiles("prod");

        assertThatThrownBy(() -> new SecurityConfig().passwordEncoder(DEV, env))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void beanSobeComPepperDeDevEmDev() {
        var env = new MockEnvironment();
        env.setActiveProfiles("local", "dev");

        assertThat(new SecurityConfig().passwordEncoder(DEV, env)).isNotNull();
    }

    /** Um só pepper público: o que o pom.xml entrega ao Surefire é o mesmo da constante. */
    @Test
    void surefireUsaOPepperDeDev() {
        assertThat(System.getenv("PASSWORD_PEPPER")).isEqualTo(DEV);
    }
}
