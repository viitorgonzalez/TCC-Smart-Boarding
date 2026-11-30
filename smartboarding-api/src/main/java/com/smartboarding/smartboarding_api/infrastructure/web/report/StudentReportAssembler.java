package com.smartboarding.smartboarding_api.infrastructure.web.report;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportDetailResponse;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportDetailResponse.Passenger;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportDetailResponse.ProposedVehicle;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportSummaryResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/// Projeta o relatório para o aluno. O snapshot gravado traz e-mail e id de
/// cada inscrito (o admin precisa deles); aqui só passa o que o aluno pode ver.
/// ObjectMapper próprio: não depende de qual Jackson o contexto carregou.
@Slf4j
@Component
public class StudentReportAssembler {

    private final ObjectMapper json = new ObjectMapper();

    public StudentReportSummaryResponse summary(Report report) {
        return new StudentReportSummaryResponse(report.getId(), report.getDailyList().getDate(),
                report.getDailyList().getRoute().getName(), report.getTotalEntries());
    }

    public StudentReportDetailResponse detail(Report report) {
        List<Passenger> passengers = new ArrayList<>();
        int roundTrip = 0;
        int toCampus = 0;
        int fromCampus = 0;
        for (JsonNode item : array(report.getSnapshotData())) {
            String tripType = text(item, "tripType");
            if ("ROUND_TRIP".equals(tripType)) roundTrip++;
            else if ("TO_CAMPUS".equals(tripType)) toCampus++;
            else if ("FROM_CAMPUS".equals(tripType)) fromCampus++;
            passengers.add(new Passenger(text(item, "fullName"), tripType,
                    "true".equals(text(item, "addedByAdmin"))));
        }
        List<ProposedVehicle> vehicles = new ArrayList<>();
        for (JsonNode item : array(report.getProposedVehicles())) {
            vehicles.add(new ProposedVehicle(text(item, "label"), item.path("capacity").asInt()));
        }
        return new StudentReportDetailResponse(report.getId(), report.getDailyList().getDate(),
                report.getDailyList().getRoute().getName(), report.getTotalEntries(),
                roundTrip, toCampus, fromCampus, passengers, vehicles, report.getCapacityShortfall());
    }

    /// Campo gravado como texto ou booleano (o snapshot grava `"true"`).
    private static String text(JsonNode item, String field) {
        JsonNode node = item.get(field);
        return node == null || node.isNull() ? null : node.asText();
    }

    private Iterable<JsonNode> array(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        try {
            JsonNode node = json.readTree(raw);
            return node.isArray() ? node : List.of();
        } catch (Exception e) {
            log.warn("JSON de relatório ilegível: {}", e.getMessage());
            return List.of();
        }
    }
}
