package com.smartboarding.smartboarding_api.infrastructure.web.report.dto;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/// Detalhe do relatório para o aluno (RF16, seção 5.1.10): totais por
/// direção, passageiros e veículos propostos. De cada passageiro vai só o
/// nome, a direção e se foi incluído pelo admin — nunca e-mail nem id.
public record StudentReportDetailResponse(UUID id, LocalDate listDate, String routeName,
                                          int totalEntries, int roundTrip, int toCampus,
                                          int fromCampus, List<Passenger> passengers,
                                          List<ProposedVehicle> proposedVehicles,
                                          int capacityShortfall) {

    public record Passenger(String fullName, String tripType, boolean addedByAdmin) {}

    public record ProposedVehicle(String label, int capacity) {}
}
