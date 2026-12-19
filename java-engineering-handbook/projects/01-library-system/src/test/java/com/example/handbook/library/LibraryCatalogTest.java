package com.example.handbook.library;

import org.junit.jupiter.api.Test;
import java.nio.file.*;
import static org.junit.jupiter.api.Assertions.*;

class LibraryCatalogTest {
    @Test
    void borrowAndExportWorks() throws Exception {
        LibraryCatalog catalog = new LibraryCatalog();
        catalog.addBook(new LibraryCatalog.Book("978-01", "Effective Java", 2));
        LibraryCatalog.Book remaining = catalog.borrow("978-01");
        assertEquals(1, remaining.copies());

        Path temp = Files.createTempFile("catalog", ".csv");
        try {
            catalog.exportCsv(temp);
            assertTrue(Files.readString(temp).contains("Effective Java,1"));
        } finally {
            Files.deleteIfExists(temp);
        }
    }
}
