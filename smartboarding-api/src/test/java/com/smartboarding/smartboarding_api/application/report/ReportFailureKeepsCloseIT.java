package com.smartboarding.smartboarding_api.application.report;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.in.ManageDailyListUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import com.smartboarding.smartboarding_api.domain.vehicle.port.out.VehicleRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

/// Precisa dos proxies transacionais de verdade: uma exceção que atravessa o
/// `@Transactional` do relatório marcaria a transação do fechamento como
/// rollback-only, e o try/catch de quem chama não salvaria o fechamento.
/// Com mocks no lugar do use case de relatório, isso nunca aparece.
@Testcontainers
@SpringBootTest
class ReportFailureKeepsCloseIT {

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @MockitoBean VehicleRepositoryPort vehicleRepository;

    @Autowired RouteRepositoryPort routeRepository;
    @Autowired DailyListRepositoryPort dailyListRepository;
    @Autowired ManageDailyListUseCase manageDailyListUseCase;

    @Test
    void falhaAoGerarRelatorioNaoDesfazOFechamentoManual() {
        when(vehicleRepository.findAllByRouteId(any())).thenThrow(new IllegalStateException("frota fora"));
        Route route = routeRepository.save(Route.builder()
                .name("Rota IT " + UUID.randomUUID()).isActive(true)
                .openTime(LocalTime.MIDNIGHT).closeTime(LocalTime.of(16, 0)).build());
        DailyList list = dailyListRepository.save(DailyList.builder()
                .route(route).date(LocalDate.now()).status(ListStatus.OPEN).build());

        manageDailyListUseCase.setStatus(list.getId(), ListStatus.CLOSED, "Ônibus quebrou");

        assertThat(dailyListRepository.findById(list.getId()).orElseThrow().getStatus())
                .isEqualTo(ListStatus.CLOSED);
    }
}
