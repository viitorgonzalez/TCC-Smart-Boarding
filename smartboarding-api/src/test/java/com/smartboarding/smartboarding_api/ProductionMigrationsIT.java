package com.smartboarding.smartboarding_api;

import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@Testcontainers
@SpringBootTest
@TestPropertySource(properties = "spring.flyway.locations=classpath:db/migration")
class ProductionMigrationsIT {

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @Autowired
    UserRepositoryPort userRepository;

    @Autowired
    JdbcTemplate jdbc;

    // Caso do teste bancoDeProducaoNasceSoComOSchema().
    private void semOSeedOBancoNasceVazioESemAdmin() {
        assertThat(userRepository.findAll()).isEmpty();
        assertThat(userRepository.countAdmins()).isZero();
    }

    /** Nenhum script de db/seed (V2 com as contas, V8 com os hashes do pepper de dev). */
    // Caso do teste bancoDeProducaoNasceSoComOSchema().
    private void producaoNaoAplicaNenhumScriptDoSeed() {
        List<String> scripts = jdbc.queryForList(
                "select script from flyway_schema_history where success", String.class);

        assertThat(scripts).isNotEmpty();
        assertThat(scripts).noneMatch(s -> s.contains("seed"));
    }

    @Test
    void bancoDeProducaoNasceSoComOSchema() throws Exception {
        semOSeedOBancoNasceVazioESemAdmin();
        novoCaso();
        producaoNaoAplicaNenhumScriptDoSeed();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {

    }
}
